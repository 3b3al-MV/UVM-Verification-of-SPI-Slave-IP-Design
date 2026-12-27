# Tested with Verilator 5.054, Z3 5.5.0 and Accellera UVM 2020.3.1 on macOS.
#
#   make            run the fixed design in all four SPI modes (must pass)
#   make original   run the unmodified Nandland design (must fail, see README)
#   make faults     break the design on purpose and check that the bench notices
#   make coverage   code coverage of the fixed design
#
# Results go to $(BUILD)/<name>/run.log. Set BUILD to use another folder.

UVM_HOME ?= uvm-core
FRAMES   ?= 600
SEED     ?= 1
JOBS     ?= 4

# Verilator cannot build in a path that contains a space. Use a private folder
# in the home directory then, not /tmp, which other users can write to.
ifeq ($(words $(CURDIR)),1)
BUILD ?= build
else
BUILD ?= $(HOME)/.cache/spi_uvm_build
endif

TB   = Codes/interface.sv Codes/spi_pkg.sv Codes/assertions.sv Codes/spi_top_testbench.sv
DEPS = $(TB) $(wildcard Codes/spi_*.sv) Makefile

VFLAGS = --binary --timing --assert --coverage --trace-vcd -j $(JOBS) \
         --timescale 1ns/1ps --top-module top_tb --CFLAGS -O0 \
         -Wno-fatal -Wno-lint \
         +incdir+$(UVM_HOME)/src +incdir+Codes +define+UVM_NO_DPI

RUN_ARGS = +verilator+seed+$(SEED) +FRAMES=$(FRAMES) +UVM_NO_RELNOTES

.PHONY: all fixed original faults coverage check_uvm FORCE
.PRECIOUS: $(BUILD)/%/Vtop_tb $(BUILD)/%/run.log

all: fixed

fixed: $(BUILD)/fixed/run.log
	@grep -E '^UVM_.*\[(SCB|COV|TEST)\]' $< | sed 's/.*\] //'
	@grep -q 'TEST PASSED' $<

original: $(BUILD)/original/run.log
	@grep -E '^UVM_.*\[(SCB|TEST)\]' $< | sed 's/.*\] //'
	@grep -q 'TEST FAILED' $<

coverage: fixed
	@python3 scripts/design_coverage.py $(BUILD)/fixed/coverage.dat design_fixed.sv

faults: check_uvm
	@UVM_HOME="$(UVM_HOME)" BUILD="$(BUILD)" JOBS="$(JOBS)" sh faults/run_faults.sh

$(BUILD)/fixed/Vtop_tb:    Codes/design_fixed.sv
$(BUILD)/original/Vtop_tb: Codes/design.sv
$(BUILD)/%/Vtop_tb: $(DEPS) | check_uvm
	@mkdir -p $(BUILD)/$*
	@rm -f $(BUILD)/$*/Vtop_tb*   # Verilator cannot reuse old files after a source change
	verilator $(VFLAGS) --Mdir $(BUILD)/$* $(UVM_HOME)/src/uvm_pkg.sv $(filter %design.sv %design_fixed.sv,$^) $(TB) > $(BUILD)/$*/build.log 2>&1 \
	  || { tail -20 $(BUILD)/$*/build.log; exit 1; }

$(BUILD)/%/run.log: $(BUILD)/%/Vtop_tb FORCE
	@cd $(BUILD)/$* && ./Vtop_tb $(RUN_ARGS) > run.log 2>&1; true

check_uvm:
	@test -f "$(UVM_HOME)/src/uvm_pkg.sv" || { echo "Set UVM_HOME to the Accellera UVM folder (see README.md)"; exit 1; }
