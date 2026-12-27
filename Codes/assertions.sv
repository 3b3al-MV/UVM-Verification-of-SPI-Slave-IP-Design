// Timing rules, checked on every clock. The bind line at the end attaches this
// module to every SPI_Slave, so the design file needs no changes.
`include "uvm_macros.svh"

module spi_slave_assertions #(parameter SPI_MODE = 0) (
  input       i_Rst_L,
  input       i_Clk,
  input       o_RX_DV,
  input [7:0] o_RX_Byte,
  input       i_SPI_Clk,
  input       o_SPI_MISO,
  input       i_SPI_MOSI,
  input       i_SPI_CS_n
);
  import uvm_pkg::*;

  localparam bit CPOL       = (SPI_MODE == 2 || SPI_MODE == 3);
  localparam bit READ_LEVEL = (SPI_MODE == 0 || SPI_MODE == 3);  // clock level after the read edge

  // Find the read edge and count the bits of each byte.
  logic       old_sck;
  logic [2:0] bits;
  wire read_edge = !i_SPI_CS_n && (i_SPI_Clk != old_sck) && (i_SPI_Clk == READ_LEVEL);
  wire byte_done = read_edge && (bits == 3'd7);

  always @(posedge i_Clk) begin
    old_sck <= i_SPI_Clk;
    if (i_SPI_CS_n)     bits <= 3'd0;
    else if (read_edge) bits <= bits + 3'd1;
  end

  function automatic void broken(string rule);
    `uvm_error("SVA", $sformatf("mode %0d: %s", SPI_MODE, rule))
  endfunction

  // ---- Rules for the design ----

  a_reset: assert property (@(posedge i_Clk) !i_Rst_L |=> !o_RX_DV && o_RX_Byte == 8'h00)
    else broken("outputs are not zero in reset");

  a_miso_stable: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    read_edge |-> $stable(o_SPI_MISO))
    else broken("MISO changed on the read edge");

  a_rx_dv_arrives: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    byte_done |-> ##[1:3] o_RX_DV)
    else broken("no o_RX_DV within 3 clocks after the 8th bit");

  a_rx_dv_has_cause: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    o_RX_DV |-> $past(byte_done, 1) || $past(byte_done, 2) || $past(byte_done, 3))
    else broken("o_RX_DV without a finished byte");

  a_rx_dv_one_clock: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    o_RX_DV |=> !o_RX_DV)
    else broken("o_RX_DV is longer than one clock");

  a_rx_byte_holds: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    !o_RX_DV |-> $stable(o_RX_Byte))
    else broken("o_RX_Byte changed without o_RX_DV");

  // ---- Rules for the testbench driver ----

  a_whole_bytes: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    $rose(i_SPI_CS_n) |-> bits == 3'd0)
    else broken("chip select went high in the middle of a byte");

  a_idle_level: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    $fell(i_SPI_CS_n) |-> i_SPI_Clk == CPOL)
    else broken("SPI clock idles at the wrong level");

  a_mosi_stable: assert property (@(posedge i_Clk) disable iff (!i_Rst_L)
    read_edge |-> $stable(i_SPI_MOSI))
    else broken("MOSI changed on the read edge");

endmodule

bind SPI_Slave spi_slave_assertions #(.SPI_MODE(SPI_MODE)) u_assertions (.*);
