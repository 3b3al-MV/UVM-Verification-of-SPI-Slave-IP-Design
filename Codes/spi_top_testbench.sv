// Without this line the time unit can default to 1 second. UVM stops every test
// after 9200 seconds, which was only 920 clocks in the 2024 run.
`timescale 1ns/1ps

module top_tb;
  import uvm_pkg::*;
  import spi_pkg::*;

  bit i_Clk;
  always #5 i_Clk = ~i_Clk;  // 100 MHz

  spi_interface intf (i_Clk);

  // Four copies of the design on one SPI bus, one for each SPI mode.
  for (genvar m = 0; m < 4; m++) begin : slave
    SPI_Slave #(.SPI_MODE(m)) dut (
      .i_Rst_L    (intf.i_Rst_L),
      .i_Clk      (i_Clk),
      .o_RX_DV    (intf.o_RX_DV[m]),
      .o_RX_Byte  (intf.o_RX_Byte[m]),
      .i_TX_DV    (intf.i_TX_DV[m]),
      .i_TX_Byte  (intf.i_TX_Byte),
      .i_SPI_Clk  (intf.i_SPI_Clk),
      .o_SPI_MISO (intf.o_SPI_MISO[m]),
      .i_SPI_MOSI (intf.i_SPI_MOSI),
      .i_SPI_CS_n (intf.i_SPI_CS_n[m])
    );
  end

  initial begin
    uvm_config_db#(virtual spi_interface)::set(null, "*", "vif", intf);
    if ($test$plusargs("WAVES")) begin
      $dumpfile("dump.vcd");
      $dumpvars;
    end
    run_test("spi_test");
  end

endmodule
