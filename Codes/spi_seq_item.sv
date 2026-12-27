// One SPI frame: chip select goes low, 1 to 8 bytes move in both directions,
// chip select goes high. A frame longer than one byte is a back-to-back
// transfer, because chip select stays low between the bytes.
class spi_seq_item extends uvm_sequence_item;

  rand bit [1:0]    mode;          // SPI mode, and the slave to select
  rand bit [7:0]    mosi_bytes[];  // master to slave
  rand bit [7:0]    miso_bytes[];  // slave to master, loaded with i_TX_DV
  rand int unsigned idle_clks;     // i_Clk cycles with chip select high after the frame

  constraint c_len  { mosi_bytes.size() inside {[1:8]};
                      miso_bytes.size() == mosi_bytes.size(); }
  constraint c_idle { idle_clks inside {[4:20]}; }

  `uvm_object_utils(spi_seq_item)

  function new(string name = "spi_seq_item");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("mode %0d, %0d byte(s), idle %0d", mode, mosi_bytes.size(), idle_clks);
  endfunction

endclass

// One byte that the monitor saw. The same class is used for a byte on the SPI
// pins, a byte loaded with i_TX_DV, and a byte reported with o_RX_DV.
class spi_byte_item extends uvm_sequence_item;

  bit [1:0]    mode;
  bit [7:0]    data;       // MOSI byte, loaded byte or received byte
  bit [7:0]    miso;       // MISO byte, only for bytes on the SPI pins
  int unsigned pos;        // position in the frame, 0 = first byte
  int unsigned idle_clks;  // chip-select-high time before this frame

  `uvm_object_utils(spi_byte_item)

  function new(string name = "spi_byte_item");
    super.new(name);
  endfunction

endclass
