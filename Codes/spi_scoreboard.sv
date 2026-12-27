`uvm_analysis_imp_decl(_load)
`uvm_analysis_imp_decl(_pins)
`uvm_analysis_imp_decl(_rx)

// Checks both directions of every slave.
//
//   Receive:  the byte seen on MOSI must equal o_RX_Byte.
//   Transmit: the byte loaded with i_TX_DV must equal the byte seen on MISO.
//
// Expected bytes wait in a queue. At the end every queue must be empty and the
// number of checks must match the number of bytes sent, so a test in which
// nothing happens fails.
class spi_scoreboard extends uvm_scoreboard;

  `uvm_component_utils(spi_scoreboard)

  uvm_analysis_imp_load #(spi_byte_item, spi_scoreboard) load_imp;
  uvm_analysis_imp_pins #(spi_byte_item, spi_scoreboard) pins_imp;
  uvm_analysis_imp_rx   #(spi_byte_item, spi_scoreboard) rx_imp;

  localparam int MAX_PRINTS = 5;  // print the first mismatches, count the rest

  bit [7:0]    exp_rx[4][$];
  bit [7:0]    exp_tx[4][$];
  int unsigned rx_pass[4], rx_fail[4], tx_pass[4], tx_fail[4];
  int unsigned lost, extra, prints;
  int unsigned bytes_sent;  // set by the test before the check phase

  function new(string name, uvm_component parent);
    super.new(name, parent);
    load_imp = new("load_imp", this);
    pins_imp = new("pins_imp", this);
    rx_imp   = new("rx_imp", this);
  endfunction

  function void write_load(spi_byte_item t);
    exp_tx[t.mode].push_back(t.data);
  endfunction

  function void write_pins(spi_byte_item t);
    exp_rx[t.mode].push_back(t.data);
    if (exp_tx[t.mode].size() == 0) begin
      extra++;
      mismatch($sformatf("mode %0d: MISO byte with nothing loaded", t.mode));
    end
    else compare_byte("transmit", t.mode, exp_tx[t.mode].pop_front(), t.miso, tx_pass, tx_fail);
  endfunction

  function void write_rx(spi_byte_item t);
    if (exp_rx[t.mode].size() == 0) begin
      extra++;
      mismatch($sformatf("mode %0d: o_RX_DV with no byte on MOSI", t.mode));
    end
    else compare_byte("receive", t.mode, exp_rx[t.mode].pop_front(), t.data, rx_pass, rx_fail);
  endfunction

  function void compare_byte(string path, int mode, bit [7:0] expected, bit [7:0] actual,
                             ref int unsigned pass[4], ref int unsigned fail[4]);
    if (actual === expected) pass[mode]++;
    else begin
      fail[mode]++;
      mismatch($sformatf("mode %0d %s: expected %02h, got %02h", mode, path, expected, actual));
    end
  endfunction

  function void mismatch(string msg);
    if (prints < MAX_PRINTS) `uvm_info("SCB", {"MISMATCH ", msg}, UVM_NONE)
    prints++;
  endfunction

  function void check_phase(uvm_phase phase);
    int unsigned checks, fails;
    super.check_phase(phase);

    for (int m = 0; m < 4; m++) begin
      lost   += exp_rx[m].size() + exp_tx[m].size();
      checks += rx_pass[m] + rx_fail[m] + tx_pass[m] + tx_fail[m];
      fails  += rx_fail[m] + tx_fail[m];
      `uvm_info("SCB", $sformatf("mode %0d: receive %0d pass %0d fail, transmit %0d pass %0d fail",
                m, rx_pass[m], rx_fail[m], tx_pass[m], tx_fail[m]), UVM_NONE)
    end
    `uvm_info("SCB", $sformatf("total: %0d bytes sent, %0d checks, %0d fail, %0d lost, %0d extra",
              bytes_sent, checks, fails, lost, extra), UVM_NONE)

    if (fails != 0) `uvm_error("SCB", $sformatf("%0d of %0d checks failed", fails, checks))
    if (lost  != 0) `uvm_error("SCB", $sformatf("%0d expected bytes never arrived", lost))
    if (extra != 0) `uvm_error("SCB", $sformatf("%0d bytes arrived that nobody sent", extra))
    if (checks == 0)
      `uvm_error("SCB", "Nothing was checked")
    else if (checks != 2 * bytes_sent)
      `uvm_error("SCB", $sformatf("Expected %0d checks, did %0d", 2 * bytes_sent, checks))
  endfunction

endclass
