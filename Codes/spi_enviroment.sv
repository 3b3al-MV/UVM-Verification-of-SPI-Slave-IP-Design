// Connects the monitor to the scoreboard and the coverage collector.
class spi_environment extends uvm_env;

  `uvm_component_utils(spi_environment)

  spi_agent      agt;
  spi_scoreboard scb;
  spi_coverage   cov;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = spi_agent::type_id::create("agt", this);
    scb = spi_scoreboard::type_id::create("scb", this);
    cov = spi_coverage::type_id::create("cov", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agt.mon.load_ap.connect(scb.load_imp);
    agt.mon.pins_ap.connect(scb.pins_imp);
    agt.mon.rx_ap.connect(scb.rx_imp);
    agt.mon.pins_ap.connect(cov.analysis_export);
  endfunction

endclass
