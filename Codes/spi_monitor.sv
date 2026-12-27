// Watches the pins and rebuilds bytes. It never uses what the driver meant to
// send, only what really happened on the wires.
class spi_monitor extends uvm_monitor;

  `uvm_component_utils(spi_monitor)

  virtual spi_interface vif;

  uvm_analysis_port #(spi_byte_item) load_ap;  // host loaded a byte (i_TX_DV)
  uvm_analysis_port #(spi_byte_item) pins_ap;  // 8 bits finished on the SPI pins
  uvm_analysis_port #(spi_byte_item) rx_ap;    // slave reported a byte (o_RX_DV)

  function new(string name, uvm_component parent);
    super.new(name, parent);
    load_ap = new("load_ap", this);
    pins_ap = new("pins_ap", this);
    rx_ap   = new("rx_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual spi_interface)::get(this, "", "vif", vif))
      `uvm_fatal("MON", "No virtual interface")
  endfunction

  // The clock level just after the edge on which data must be read.
  // Modes 0 and 3 read on the rising edge, modes 1 and 2 on the falling edge.
  static function bit sample_level(int mode);
    return (mode == 0 || mode == 3);
  endfunction

  task run_phase(uvm_phase phase);
    bit          sck, old_sck, old_mosi;
    bit [3:0]    cs_n, miso, old_miso;
    bit [7:0]    mosi_sr, miso_sr;
    int unsigned bits, pos, idle, idle_before;

    forever begin
      @(vif.mon_cb);
      sck  = vif.mon_cb.i_SPI_Clk;
      cs_n = vif.mon_cb.i_SPI_CS_n;
      miso = vif.mon_cb.o_SPI_MISO;

      if (vif.mon_cb.i_Rst_L) begin

        for (int m = 0; m < 4; m++)
          if (vif.mon_cb.i_TX_DV[m]) send(load_ap, m, vif.mon_cb.i_TX_Byte);

        if (cs_n == 4'b1111) begin
          if (bits != 0) `uvm_error("MON", $sformatf("Frame ended after %0d extra bits", bits))
          bits = 0;
          pos  = 0;
          idle++;
        end
        else begin
          if (idle != 0) begin idle_before = idle; idle = 0; end
          for (int m = 0; m < 4; m++)
            // Use the OLD data values: a real master reads what was on the
            // wire just before the clock edge.
            if (!cs_n[m] && sck != old_sck && sck == sample_level(m)) begin
              mosi_sr = {mosi_sr[6:0], old_mosi};
              miso_sr = {miso_sr[6:0], old_miso[m]};
              bits++;
              if (bits == 8) begin
                send(pins_ap, m, mosi_sr, miso_sr, pos, idle_before);
                bits = 0;
                pos++;
              end
            end
        end

        for (int m = 0; m < 4; m++)
          if (vif.mon_cb.o_RX_DV[m]) send(rx_ap, m, vif.mon_cb.o_RX_Byte[m]);
      end

      old_sck  = sck;
      old_mosi = vif.mon_cb.i_SPI_MOSI;
      old_miso = miso;
    end
  endtask

  function void send(uvm_analysis_port #(spi_byte_item) ap, int mode, bit [7:0] data,
                     bit [7:0] miso = 0, int unsigned pos = 0, int unsigned idle = 0);
    spi_byte_item t = spi_byte_item::type_id::create("t");
    t.mode      = mode[1:0];
    t.data      = data;
    t.miso      = miso;
    t.pos       = pos;
    t.idle_clks = idle;
    ap.write(t);
  endfunction

endclass
