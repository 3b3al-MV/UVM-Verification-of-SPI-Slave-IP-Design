// Random frames in random modes.
class spi_random_sequence extends uvm_sequence #(spi_seq_item);

  `uvm_object_utils(spi_random_sequence)

  int unsigned frames = 600;

  function new(string name = "spi_random_sequence");
    super.new(name);
  endfunction

  task body();
    repeat (frames) begin
      req = spi_seq_item::type_id::create("req");
      start_item(req);
      if (!req.randomize()) `uvm_fatal("SEQ", "randomize() failed")
      finish_item(req);
    end
  endtask

endclass

// Values that random data can miss: all zeros, all ones, alternating bits, and
// a single 1 in each position. Every value runs in every mode, both ways.
class spi_corner_sequence extends uvm_sequence #(spi_seq_item);

  `uvm_object_utils(spi_corner_sequence)

  bit [7:0] corners[12] = '{8'h00, 8'hFF, 8'hAA, 8'h55,
                            8'h01, 8'h02, 8'h04, 8'h08, 8'h10, 8'h20, 8'h40, 8'h80};

  function new(string name = "spi_corner_sequence");
    super.new(name);
  endfunction

  task body();
    for (int m = 0; m < 4; m++)
      foreach (corners[i]) begin
        req = spi_seq_item::type_id::create("req");
        start_item(req);
        req.mode       = m[1:0];
        req.mosi_bytes = new[1];
        req.miso_bytes = new[1];
        req.mosi_bytes[0] = corners[i];
        req.miso_bytes[0] = ~corners[i];  // different, so a swapped path is visible
        req.idle_clks  = 4;
        finish_item(req);
      end
  endtask

endclass
