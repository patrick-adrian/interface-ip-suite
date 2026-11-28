//==============================================================================
//  Class:        pcie_tlp_rx_env
//  Description:  Verification environment for pcie_tlp_rx:
//
//      test --put()--> pcie_tlp_src_driver --> DUT --> pcie_tlp_rx_out_monitor
//                       | sent_mbx         |              | out_mbx
//                       |          pcie_tlp_monitor       |      pcie_tlp_rx_sink (TREADY)
//                       |                  | pkt_mbx      |
//                       v                  v              v
//                       pcie_tlp_rx_scoreboard (+ model, block cov, TLP cov)
//==============================================================================

class pcie_tlp_rx_env;

    virtual pcie_tlp_tb_if       vif;
    virtual pcie_tlp_rx_out_if   out_vif;

    pcie_tlp_cfg                 cfg;
    pcie_tlp_src_driver          drv;
    pcie_tlp_monitor             in_mon;
    pcie_tlp_rx_out_monitor      out_mon;
    pcie_tlp_rx_sink             sink;
    pcie_tlp_rx_model            model;
    pcie_tlp_rx_cov              cov;
    pcie_tlp_cov                 pcov;
    pcie_tlp_rx_scoreboard       sb;

    logic [2:0]                  mps_enc = 3'd5;    // 4096 bytes until a test changes it
    int unsigned                 timeout_cycles = 200000;

    function new(virtual pcie_tlp_tb_if vif, virtual pcie_tlp_rx_out_if out_vif);
        int unsigned t;
        this.vif     = vif;
        this.out_vif = out_vif;

        cfg        = new();
        cfg.data_w = DATA_W;
        cfg.validate();

        drv     = new(vif, cfg);
        in_mon  = new(vif, cfg);
        out_mon = new(out_vif);
        sink    = new(out_vif);
        model   = new();
        cov     = new();
        pcov    = new();
        sb      = new(in_mon.pkt_mbx, out_mon.out_mbx, drv.sent_mbx, model, cov, pcov);
        sb.mps_enc = mps_enc;

        if ($value$plusargs("TIMEOUT=%d", t)) timeout_cycles = t;
    endfunction

    // Called at time 0, before the first clock edge.
    function void init_signals();
        drv.init_signals();
        out_vif.tready      = 1'b0;
        out_vif.max_payload = mps_enc;
    endfunction

    task run();
        drv.run();
        fork
            in_mon.run();
            out_mon.run();
        join_none
        sink.run();
        sb.run();
    endtask

    function bit is_idle();
        return drv.outstanding() == 0 && in_mon.idle() && out_mon.idle()
               && sb.num_checked + sb.num_flushed == in_mon.num_published;
    endfunction

    // Waits until every queued TLP has been sent, parsed, and checked.
    task wait_idle(int unsigned timeout = 0);
        int unsigned n = 0;
        if (timeout == 0) timeout = timeout_cycles;
        while (!is_idle()) begin
            `IP_WAIT_CLK(vif);
            if (++n > timeout)
                ip_report::fatal("ENV", $sformatf(
                    "timeout after %0d cycles: issued=%0d sent=%0d received=%0d parsed=%0d checked=%0d",
                    timeout, drv.num_issued, drv.num_sent, in_mon.num_published,
                    out_mon.num_published, sb.num_checked));
        end
        repeat (2) `IP_WAIT_CLK(vif);
    endtask

    // Changes Max_Payload_Size. The datasheet allows this only between TLPs;
    // the environment applies it only while idle.
    task set_mps(logic [2:0] enc);
        if (!is_idle()) ip_report::fatal("ENV", "set_mps() called with TLPs in flight");
        mps_enc             = enc;
        sb.mps_enc          = enc;
        out_vif.max_payload <= enc;
        `IP_WAIT_CLK(vif);
        ip_report::info("ENV", $sformatf("Max_Payload_Size = %0d bytes", model.mps_limit_dw(enc) * 4));
    endtask

    // Asserts reset asynchronously and releases it synchronously. With
    // mid_traffic set, TLPs may be in flight: the driver drops them, the
    // monitors discard partial TLPs, and the scoreboard drops received TLPs
    // whose output was lost.
    task reset_dut(int unsigned cycles = 5, bit mid_traffic = 0);
        if (!mid_traffic && !is_idle()) ip_report::fatal("ENV", "reset_dut() called with TLPs in flight");
        if (mid_traffic) begin
            if (!in_mon.idle())                   cov.cp_reset.sample("INPUT_MID_TLP");
            if (out_vif.cb.tvalid || !out_mon.idle()) cov.cp_reset.sample("OUTPUT_PENDING");
        end else begin
            cov.cp_reset.sample("IDLE");
        end
        vif.rst_n <= 1'b0;
        repeat (cycles) `IP_WAIT_CLK(vif);
        sb.flush();
        vif.rst_n <= 1'b1;
        `IP_WAIT_CLK(vif);
        ip_report::info("ENV", "reset released");
    endtask

    function bit report(string test_name);
        $display("");
        $display("Agent config: %s", cfg.convert2string());
        in_mon.report_stats();
        $display("Output monitor: %0d TLPs, %0d stall cycles, %0d discarded by reset",
                 out_mon.num_published, out_mon.stall_cycles, out_mon.num_discarded);
        sb.report();
        ip_covergroup::report_all(ip_report::verbosity >= IP_DEBUG);
        ip_covergroup::write_all_csv();
        return ip_report::final_report(test_name);
    endfunction

endclass
