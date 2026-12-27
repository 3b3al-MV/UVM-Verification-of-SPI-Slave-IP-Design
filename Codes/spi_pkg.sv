// All testbench classes, in the order they depend on each other.
package spi_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "spi_seq_item.sv"
  `include "spi_sequence.sv"
  `include "spi_sequencer.sv"
  `include "spi_driver.sv"
  `include "spi_monitor.sv"
  `include "spi_agent.sv"
  `include "spi_scoreboard.sv"
  `include "spi_coverage.sv"
  `include "spi_enviroment.sv"
  `include "spi_test.sv"
endpackage
