// Functional coverage, sampled once for every byte seen on the SPI pins.
class spi_coverage extends uvm_subscriber #(spi_byte_item);

  `uvm_component_utils(spi_coverage)

  covergroup cg with function sample(bit [1:0] mode, bit [7:0] mosi, bit [7:0] miso,
                                     int unsigned pos, int unsigned idle);
    cp_mode: coverpoint mode { bins m[4] = {[0:3]}; }

    // Every one of the 256 byte values, in each direction
    cp_mosi: coverpoint mosi { bins v[256] = {[0:255]}; }
    cp_miso: coverpoint miso { bins v[256] = {[0:255]}; }

    // Values that expose stuck, swapped or shifted bits
    cp_mosi_corner: coverpoint mosi {
      bins zeros = {8'h00}; bins ones = {8'hFF}; bins aa = {8'hAA}; bins h55 = {8'h55};
      bins one_hot[8] = {8'h01, 8'h02, 8'h04, 8'h08, 8'h10, 8'h20, 8'h40, 8'h80};
    }

    // Position 1 and above means a back-to-back byte: chip select stayed low
    cp_pos: coverpoint pos { bins first = {0}; bins second = {1}; bins mid = {[2:6]}; bins eighth = {7}; }

    // Gap before the frame, in i_Clk cycles
    cp_idle: coverpoint idle iff (pos == 0) { bins short_gap = {[1:10]}; bins long_gap = {[11:40]}; }

    x_mode_corner: cross cp_mode, cp_mosi_corner;
    x_mode_pos:    cross cp_mode, cp_pos;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg = new();
  endfunction

  function void write(spi_byte_item t);
    cg.sample(t.mode, t.data, t.miso, t.pos, t.idle_clks);
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COV", $sformatf("functional coverage %0.2f%%", cg.get_inst_coverage()), UVM_NONE)
    `uvm_info("COV", $sformatf("mode %0.1f%%, MOSI values %0.1f%%, MISO values %0.1f%%, corners %0.1f%%, position %0.1f%%, gap %0.1f%%",
              cg.cp_mode.get_inst_coverage(), cg.cp_mosi.get_inst_coverage(), cg.cp_miso.get_inst_coverage(),
              cg.cp_mosi_corner.get_inst_coverage(), cg.cp_pos.get_inst_coverage(), cg.cp_idle.get_inst_coverage()), UVM_NONE)
    `uvm_info("COV", $sformatf("mode x corner %0.1f%%, mode x position %0.1f%%",
              cg.x_mode_corner.get_inst_coverage(), cg.x_mode_pos.get_inst_coverage()), UVM_NONE)
  endfunction

endclass
