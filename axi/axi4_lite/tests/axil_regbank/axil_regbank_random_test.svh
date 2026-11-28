//==============================================================================
//  Test:         axil_regbank_random_test
//  Intent:       Constrained-random pipelined traffic, checked by the
//                scoreboard, in phases that shift the stimulus:
//                  1. default delays and full READY
//                  2. random BREADY/RREADY backpressure
//                  3. unaligned addresses allowed
//                  4. two "hot" registers, mostly zero delay (same-cycle
//                     read/write hazards)
//                reg_hw_i is re-randomized between phases.
//  Plusargs:     +NUM_TXNS=<n>  total transactions (default 2000)
//==============================================================================

class axil_regbank_random_test extends axil_regbank_base_test;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        int unsigned num_txns = 2000;
        int unsigned per_phase;
        void'($value$plusargs("NUM_TXNS=%d", num_txns));
        per_phase = (num_txns + 3) / 4;

        randomize_hw();
        ip_report::info("TEST", "phase 1: default");
        random_traffic(per_phase);

        randomize_hw();
        ip_report::info("TEST", "phase 2: backpressure");
        env.cfg.bready_pct = $urandom_range(20, 80);
        env.cfg.rready_pct = $urandom_range(20, 80);
        random_traffic(per_phase);
        env.wait_idle();
        env.cfg.bready_pct = 100;
        env.cfg.rready_pct = 100;

        randomize_hw();
        ip_report::info("TEST", "phase 3: unaligned");
        env.cfg.allow_unaligned = 1;
        random_traffic(per_phase);
        env.wait_idle();
        env.cfg.allow_unaligned = 0;

        randomize_hw();
        ip_report::info("TEST", "phase 4: hot registers");
        env.cfg.zero_delay_pct = 90;
        random_traffic(per_phase, 8, 100, 0, (NUM_REGS > 1) ? 1 : 0);
    endtask

endclass
