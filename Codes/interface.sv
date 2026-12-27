// Signals between the testbench and the four SPI slaves.
//
// The bus works like a real one: one master, shared clock and MOSI, and one
// chip select per slave. Slave number = SPI mode, so slave 2 runs in mode 2.
interface spi_interface (input logic i_Clk);

  logic            i_Rst_L;

  // Host side of each slave (i_Clk domain)
  logic [3:0]      o_RX_DV;
  logic [3:0][7:0] o_RX_Byte;
  logic [3:0]      i_TX_DV;
  logic [7:0]      i_TX_Byte;

  // SPI side
  logic            i_SPI_Clk;
  logic            i_SPI_MOSI;
  logic [3:0]      i_SPI_CS_n;
  logic [3:0]      o_SPI_MISO;

  // The driver changes signals 1 ns after the clock edge, so the design never
  // sees a signal move at the same moment as its clock.
  clocking drv_cb @(posedge i_Clk);
    default input #1step output #1ns;
    output i_Rst_L, i_TX_DV, i_TX_Byte, i_SPI_Clk, i_SPI_MOSI, i_SPI_CS_n;
  endclocking

  // The monitor only looks. It reads each signal just before the clock edge.
  clocking mon_cb @(posedge i_Clk);
    default input #1step;
    input i_Rst_L, o_RX_DV, o_RX_Byte, i_TX_DV, i_TX_Byte;
    input i_SPI_Clk, i_SPI_MOSI, i_SPI_CS_n, o_SPI_MISO;
  endclocking

endinterface
