// Plays two roles: the SPI master (clock, MOSI, chip select) and the host that
// loads the slave's next byte with i_TX_DV.
//
// The driver makes the SPI clock itself, so each byte gets exactly 8 pulses.
class spi_driver extends uvm_driver #(spi_seq_item);

  `uvm_component_utils(spi_driver)

  // i_Clk cycles in half an SPI clock. SPI clock = i_Clk / 8, and the design
  // needs i_Clk to be at least 4 times faster.
  localparam int HALF = 4;

  virtual spi_interface vif;
  int unsigned bytes_sent;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual spi_interface)::get(this, "", "vif", vif))
      `uvm_fatal("DRV", "No virtual interface")
  endfunction

  task run_phase(uvm_phase phase);
    reset_dut();
    forever begin
      seq_item_port.get_next_item(req);
      drive_frame(req);
      seq_item_port.item_done();
    end
  endtask

  task ticks(int unsigned n);
    repeat (n) @(vif.drv_cb);
  endtask

  // The SPI side of the design has no reset pin. A rising chip select clears
  // it, so chip select starts low and goes high while i_Rst_L is still low.
  task reset_dut();
    vif.i_Rst_L    = 0;
    vif.i_TX_DV    = 0;
    vif.i_TX_Byte  = 0;
    vif.i_SPI_Clk  = 0;
    vif.i_SPI_MOSI = 0;
    vif.i_SPI_CS_n = 4'b0000;
    ticks(2);
    vif.drv_cb.i_SPI_CS_n <= 4'b1111;
    ticks(2);
    vif.drv_cb.i_Rst_L <= 1;
    ticks(2);
  endtask

  // Give the slave the next byte to send. Takes one i_Clk cycle.
  task load_tx(bit [1:0] mode, bit [7:0] data);
    vif.drv_cb.i_TX_Byte <= data;
    vif.drv_cb.i_TX_DV   <= 4'b0001 << mode;
    ticks(1);
    vif.drv_cb.i_TX_DV   <= 4'b0000;
  endtask

  // CPOL = level of the idle clock.
  // CPHA = 0: data is read on the first edge of each pulse, changed on the second.
  // CPHA = 1: data is changed on the first edge, read on the second.
  task drive_frame(spi_seq_item f);
    bit cpol = f.mode[1];
    bit cpha = f.mode[0];
    int last = f.mosi_bytes.size() - 1;

    vif.drv_cb.i_SPI_Clk <= cpol;
    load_tx(f.mode, f.miso_bytes[0]);
    ticks(2);

    vif.drv_cb.i_SPI_CS_n <= ~(4'b0001 << f.mode);
    if (!cpha) vif.drv_cb.i_SPI_MOSI <= f.mosi_bytes[0][7];
    ticks(HALF);

    for (int b = 0; b <= last; b++) begin
      for (int i = 7; i >= 0; i--) begin
        // First edge
        vif.drv_cb.i_SPI_Clk <= ~cpol;
        if (cpha) vif.drv_cb.i_SPI_MOSI <= f.mosi_bytes[b][i];

        // The slave has now put its last bit on MISO, so the host can load the
        // next byte without disturbing this one.
        if (i == 0 && b < last) begin
          load_tx(f.mode, f.miso_bytes[b+1]);
          ticks(HALF - 1);
        end
        else ticks(HALF);

        // Second edge
        vif.drv_cb.i_SPI_Clk <= cpol;
        if (!cpha) begin
          if (i > 0)         vif.drv_cb.i_SPI_MOSI <= f.mosi_bytes[b][i-1];
          else if (b < last) vif.drv_cb.i_SPI_MOSI <= f.mosi_bytes[b+1][7];
        end
        ticks(HALF);
      end
      bytes_sent++;
    end

    vif.drv_cb.i_SPI_CS_n <= 4'b1111;
    ticks(f.idle_clks);
  endtask

endclass
