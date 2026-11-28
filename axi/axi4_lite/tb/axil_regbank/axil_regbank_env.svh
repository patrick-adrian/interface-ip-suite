//==============================================================================
//  Class:        axil_regbank_env
//  Description:  Verification environment for axil_regbank:
//
//      test --put()--> axil_master_driver --> DUT --> axil_monitor
//                                                       | resp_mbx   | done_mbx
//                                                       v            v
//                                     axil_regbank_scoreboard   axil_protocol_cov
//                                     (+ model, + regbank cov)
//==============================================================================

class axil_regbank_env;

    virtual axil_tb_if          vif;
    virtual axil_regbank_hw_if  hw_vif;

    axil_cfg                    cfg;
    axil_master_driver          drv;
    axil_monitor                mon;
    axil_regbank_model          model;
    axil_regbank_cov            rcov;
    axil_protocol_cov           pcov;
    axil_regbank_scoreboard     sb;

    int unsigned                timeout_cycles = 100000;

    function new(virtual axil_tb_if vif, virtual axil_regbank_hw_if hw_vif);
        int unsigned t;
        this.vif    = vif;
        this.hw_vif = hw_vif;

        cfg        = new();
        cfg.addr_w = ADDR_W;
        cfg.data_w = DATA_W;
        cfg.validate();

        drv   = new(vif, cfg);
        mon   = new(vif, cfg);
        model = new();
        rcov  = new();
        pcov  = new(cfg);
        sb    = new(mon.resp_mbx, hw_vif, model, rcov);

        if ($value$plusargs("TIMEOUT=%d", t)) timeout_cycles = t;
    endfunction

    task run();
        drv.run();
        fork
            mon.run();
            sample_protocol_cov();
        join_none
        sb.run();
    endtask

    protected task sample_protocol_cov();
        axil_txn t;
        forever begin
            mon.done_mbx.get(t);
            pcov.sample(t);
        end
    endtask

    function bit is_idle();
        return drv.outstanding() == 0 && mon.idle() && sb.num_processed == mon.num_published;
    endfunction

    // Waits until every issued transaction has completed and been checked,
    // then checks the hardware-side interface against the model.
    task wait_idle(int unsigned timeout = 0);
        int unsigned n = 0;
        if (timeout == 0) timeout = timeout_cycles;
        while (!is_idle()) begin
            `IP_WAIT_CLK(vif);
            if (++n > timeout)
                ip_report::fatal("ENV", $sformatf(
                    "timeout after %0d cycles: issued=%0d completed=%0d monitored=%0d checked=%0d",
                    timeout, drv.num_issued, drv.num_completed, mon.num_published, sb.num_processed));
        end
        repeat (2) `IP_WAIT_CLK(vif);
        sb.check_hw_state();
    endtask

    // Asserts reset asynchronously and releases it synchronously, as AXI
    // requires. Call only while idle.
    task reset_dut(int unsigned cycles = 5);
        if (!is_idle()) ip_report::fatal("ENV", "reset_dut() called with transactions in flight");
        `IP_WAIT_CLK(vif);
        vif.rst_n <= 1'b0;
        repeat (cycles) `IP_WAIT_CLK(vif);
        vif.rst_n <= 1'b1;
        model.reset();
        ip_report::info("ENV", "reset released");
    endtask

    // Changes a hardware input. Call only while idle so no read is in flight
    // that could observe either value.
    task set_hw(int unsigned idx, logic [DATA_W-1:0] value);
        if (!is_idle()) ip_report::fatal("ENV", "set_hw() called with transactions in flight");
        hw_vif.reg_hw[idx] <= value;
        model.hw[idx] = value;
        `IP_WAIT_CLK(vif);
    endtask

    function bit report(string test_name);
        $display("");
        $display("Agent config: %s", cfg.convert2string());
        mon.report_stats();
        sb.report();
        ip_covergroup::report_all(ip_report::verbosity >= IP_DEBUG);
        ip_covergroup::write_all_csv();
        return ip_report::final_report(test_name);
    endfunction

endclass
