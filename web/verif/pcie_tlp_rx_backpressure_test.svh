//==============================================================================
//  Test:         pcie_tlp_rx_backpressure_test
//  Intent:       Output backpressure:
//                  - With m_tlp_tready held low, the parser stops accepting
//                    input once its output buffer is full (two beats) and
//                    the head beat is held unchanged; releasing TREADY
//                    drains everything in order.
//                  - Random TREADY duty cycles of 10%, 50%, and 90%,
//                    combined with gaps on the input.
//==============================================================================

class pcie_tlp_rx_backpressure_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        int unsigned pcts[3] = '{10, 50, 90};
        int unsigned beats_before, out_before;

        // Hold TREADY low while TLPs are queued.
        env.sink.hold_low = 1;
        for (int i = 0; i < 6; i++) send(tlp(pcie_pkg::TLP_MWR, i % 2, 3 * N));
        tick(60);
        beats_before = env.in_mon.num_beats;
        out_before   = env.out_mon.num_published;
        tick(40);
        void'(ip_report::check(env.in_mon.num_beats == beats_before, "TEST",
              $sformatf("input accepted %0d beats in 40 cycles with TREADY held low",
                        env.in_mon.num_beats - beats_before)));
        void'(ip_report::check(env.out_mon.num_published == out_before && env.out_vif.cb.tvalid, "TEST",
              "output must hold a valid beat and complete nothing while TREADY is low"));
        void'(ip_report::check(env.drv.outstanding() > 0, "TEST",
              "the input must be stalled with TLPs still queued"));
        env.sink.hold_low = 0;
        env.wait_idle();

        // Random duty cycles
        foreach (pcts[i]) begin
            env.sink.ready_pct  = pcts[i];
            env.cfg.valid_pct   = 100 - pcts[i] / 2;
            env.cfg.tlp_gap_pct = 20;
            random_traffic(150);
            env.wait_idle();
        end
    endtask

endclass
