//==============================================================================
//  Test:         pcie_tlp_rx_random_test
//  Intent:       Random TLPs of every defined kind, checked by the
//                scoreboard, in phases that shift the stimulus:
//                  1. well formed, back to back
//                  2. well formed, gaps inside and between TLPs, random TREADY
//                  3. 25% malformed (any rule), gaps and backpressure
//                  4. small Max_Payload_Size (random 128 to 2048 bytes), 15% malformed
//                  5. short TLPs only (payload up to two beats), no gaps:
//                     stresses realignment and the flush cycle
//  Plusargs:     +NUM_TLPS=<n>  total TLPs (default 2000)
//==============================================================================

class pcie_tlp_rx_random_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        int unsigned num_tlps = 2000;
        int unsigned per_phase;
        void'($value$plusargs("NUM_TLPS=%d", num_tlps));
        per_phase = (num_tlps + 4) / 5;

        ip_report::info("TEST", "phase 1: well formed, back to back");
        random_traffic(per_phase);
        env.wait_idle();

        ip_report::info("TEST", "phase 2: gaps and backpressure");
        env.cfg.valid_pct   = $urandom_range(40, 90);
        env.cfg.tlp_gap_pct = 30;
        env.sink.ready_pct  = $urandom_range(30, 90);
        random_traffic(per_phase);
        env.wait_idle();

        ip_report::info("TEST", "phase 3: malformed");
        random_traffic(per_phase, 25);
        env.wait_idle();

        ip_report::info("TEST", "phase 4: small Max_Payload_Size");
        env.set_mps(3'($urandom_range(0, 4)));
        random_traffic(per_phase, 15);
        env.wait_idle();
        env.set_mps(3'd5);

        ip_report::info("TEST", "phase 5: short TLPs, no gaps");
        env.cfg.valid_pct      = 100;
        env.cfg.tlp_gap_pct    = 0;
        env.sink.ready_pct     = 100;
        env.cfg.max_payload_dw = 2 * N;
        env.cfg.max_read_dw    = 2 * N;
        random_traffic(per_phase, 10);
    endtask

endclass
