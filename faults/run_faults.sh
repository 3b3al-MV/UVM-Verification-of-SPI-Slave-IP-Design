#!/bin/sh
# Breaks copies of design_fixed.sv with each patch in this folder and checks
# that the scoreboard notices. The broken copies stay in the build folder, and
# Codes/ is never changed. Run it with "make faults".
#
# To save time, all copies go into one simulator, and +FAULT=n picks one.
# Number 0 is a control: the same design with no fault. It must pass.
: "${UVM_HOME:?}" "${BUILD:?}"
dir="$BUILD/faults"
all="$dir/broken_designs.sv"
mkdir -p "$dir"
rm -f "$dir"/Vtop_tb* "$dir"/*.log   # start clean, so old results cannot be read by mistake

# 1. One renamed copy of the design for each fault
names="00_control $(cd faults && ls *.patch | sed 's/\.patch$//')"
count=0
: > "$all"
for name in $names; do
  if [ "$name" = 00_control ]; then
    cp Codes/design_fixed.sv "$dir/one.sv"
  else
    patch -s -o "$dir/one.sv" Codes/design_fixed.sv "faults/$name.patch" || exit 1
  fi
  sed "s/^module SPI_Slave\$/module SPI_Slave_$count/" "$dir/one.sv" >> "$all"
  count=$((count + 1))
done

# 2. A module with the original name that connects the chosen copy
{
  echo "module SPI_Slave #(parameter SPI_MODE = 0) ("
  echo "  input i_Rst_L, i_Clk, output o_RX_DV, output [7:0] o_RX_Byte,"
  echo "  input i_TX_DV, input [7:0] i_TX_Byte,"
  echo "  input i_SPI_Clk, output o_SPI_MISO, input i_SPI_MOSI, i_SPI_CS_n);"
  echo "  int fault;"
  echo "  initial if (!\$value\$plusargs(\"FAULT=%d\", fault)) \$fatal(1, \"Give +FAULT=n\");"
  echo "  wire [$((count - 1)):0] dv, miso;"
  echo "  wire [$((count - 1)):0][7:0] data;"
  i=0
  while [ $i -lt $count ]; do
    echo "  SPI_Slave_$i #(SPI_MODE) copy$i (.o_RX_DV(dv[$i]), .o_RX_Byte(data[$i]), .o_SPI_MISO(miso[$i]), .*);"
    i=$((i + 1))
  done
  echo "  assign o_RX_DV = dv[fault];"
  echo "  assign o_RX_Byte = data[fault];"
  echo "  assign o_SPI_MISO = miso[fault];"
  echo "endmodule"
} >> "$all"

# 3. Build once, then run every fault at the same time
verilator --binary --timing --assert -j "${JOBS:-4}" --timescale 1ns/1ps --top-module top_tb \
  --CFLAGS -O0 -Wno-fatal -Wno-lint --Mdir "$dir" \
  "+incdir+$UVM_HOME/src" +incdir+Codes +define+UVM_NO_DPI \
  "$UVM_HOME/src/uvm_pkg.sv" "$all" Codes/interface.sv Codes/spi_pkg.sv \
  Codes/assertions.sv Codes/spi_top_testbench.sv > "$dir/build.log" 2>&1 \
  || { tail -20 "$dir/build.log"; exit 1; }

i=0
for name in $names; do
  "$dir/Vtop_tb" "+FAULT=$i" "+FRAMES=${FRAMES:-150}" +UVM_NO_RELNOTES > "$dir/$name.log" 2>&1 &
  i=$((i + 1))
done
wait

# 4. A fault counts as caught only if the test finished and the scoreboard
#    itself, not only the assertions, reported a problem.
bad=0
printf '%-26s %8s %8s %6s %6s %11s  %s\n' fault checks failed lost extra assertions result
for name in $names; do
  log="$dir/$name.log"
  total=$(sed -n 's/.*total: [0-9]* bytes sent, \([0-9]*\) checks, \([0-9]*\) fail, \([0-9]*\) lost, \([0-9]*\) extra.*/\1 \2 \3 \4/p' "$log")
  sva=$(sed -n 's/^\[SVA\] *\([0-9]*\).*/\1/p' "$log")
  set -- $total
  if [ $# -ne 4 ]; then
    result="DID NOT FINISH"; bad=1
  elif [ "$name" = 00_control ]; then
    if grep -q 'TEST PASSED' "$log"; then result="PASSED"; else result="WRONG: control failed"; bad=1; fi
  elif [ $(($2 + $3 + $4)) -gt 0 ] && grep -q 'TEST FAILED' "$log"; then
    result="CAUGHT"
  else
    result="MISSED"; bad=1
  fi
  printf '%-26s %8s %8s %6s %6s %11s  %s\n' "$name" "${1:--}" "${2:--}" "${3:--}" "${4:--}" "${sva:-0}" "$result"
done
exit $bad
