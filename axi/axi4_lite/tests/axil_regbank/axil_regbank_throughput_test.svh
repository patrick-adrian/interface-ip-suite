//==============================================================================
//  Test:         axil_regbank_throughput_test
//  Intent:       Documented throughput: one write and one read per cycle,
//                concurrently, with no request-channel stalls while the
//                manager keeps BREADY/RREADY high. N writes and N reads to
//                the same register sequence are issued back to back, so a
//                read and a write to the same register fire in the same
//                cycle every cycle (the read must return the old value; the
//                scoreboard checks this).
//==============================================================================

class axil_regbank_throughput_test extends axil_regbank_base_test;

    localparam int unsigned N = 64;
    // Cycles from enqueue to the first completion, plus margin.
    localparam int unsigned LATENCY_MAX = 3;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        int unsigned cycles = 0;
        int unsigned stalls0[string];

        env.cfg.zero_delay_pct = 100;
        env.cfg.bready_pct     = 100;
        env.cfg.rready_pct     = 100;
        tick(2);
        stalls0 = env.mon.stall_cycles;

        for (int unsigned k = 0; k < N; k++) begin
            int unsigned i = k % NUM_REGS;
            env.drv.put(axil_txn::make(env.cfg, AXIL_WRITE, reg_addr(i), 64'(rand_data())));
            env.drv.put(axil_txn::make(env.cfg, AXIL_READ, reg_addr(i)));
        end
        while (env.drv.outstanding() > 0) begin
            tick();
            cycles++;
        end

        ip_report::info("TEST", $sformatf("%0d writes + %0d reads completed in %0d cycles",
                                          N, N, cycles));
        void'(ip_report::check(cycles <= N + LATENCY_MAX, "TEST",
              $sformatf("throughput: %0d cycles for %0d write+read pairs, expected <= %0d",
                        cycles, N, N + LATENCY_MAX)));
        foreach (stalls0[ch])
            void'(ip_report::check(env.mon.stall_cycles[ch] == stalls0[ch], "TEST",
                  $sformatf("throughput: %0d stall cycles on %s", env.mon.stall_cycles[ch] - stalls0[ch], ch)));
    endtask

endclass
