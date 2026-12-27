// Runs the corner values, then random frames. +FRAMES=n sets the random count.
class spi_test extends uvm_test;

  `uvm_component_utils(spi_test)

  spi_environment env;
  virtual spi_interface vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = spi_environment::type_id::create("env", this);
    if (!uvm_config_db#(virtual spi_interface)::get(this, "", "vif", vif))
      `uvm_fatal("TEST", "No virtual interface")
    // Stop a hung test. The UVM default is 9200 seconds of simulated time.
    uvm_root::get().set_timeout(100ms);
  endfunction

  task run_phase(uvm_phase phase);
    spi_corner_sequence corners = spi_corner_sequence::type_id::create("corners");
    spi_random_sequence random  = spi_random_sequence::type_id::create("random");
    void'($value$plusargs("FRAMES=%d", random.frames));

    phase.raise_objection(this);
    corners.start(env.agt.seqr);
    random.start(env.agt.seqr);
    repeat (10) @(vif.mon_cb);  // let the last byte come out
    phase.drop_objection(this);
  endtask

  function void extract_phase(uvm_phase phase);
    super.extract_phase(phase);
    env.scb.bytes_sent = env.agt.drv.bytes_sent;
  endfunction

  function void report_phase(uvm_phase phase);
    uvm_report_server srv = uvm_report_server::get_server();
    super.report_phase(phase);
    if (srv.get_severity_count(UVM_ERROR) + srv.get_severity_count(UVM_FATAL) == 0)
      `uvm_info("TEST", "TEST PASSED", UVM_NONE)
    else
      `uvm_info("TEST", "TEST FAILED", UVM_NONE)
  endfunction

endclass
