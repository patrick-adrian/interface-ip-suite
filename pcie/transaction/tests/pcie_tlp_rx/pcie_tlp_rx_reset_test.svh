//==============================================================================
//  Test:         pcie_tlp_rx_reset_test
//  Intent:       Reset clears all parser state:
//                  - reset while idle, between bursts of traffic
//                  - reset in the middle of an input TLP (the beat counter,
//                    hold register, and flush state must not leak into the
//                    next TLP)
//                  - reset with parsed beats waiting in the output buffer
//                    (they must be discarded, not emitted after reset)
//                  - reset in the middle of random traffic with backpressure
//                After each reset, new TLPs parse correctly; the scoreboard
//                fails on any output that has no matching input.
//==============================================================================

class pcie_tlp_rx_reset_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    protected task wait_mid_input(int unsigned timeout = 1000);
        int unsigned n = 0;
        while (env.in_mon.idle()) begin
            tick();
            if (++n > timeout) ip_report::fatal("TEST", "no TLP started on the input");
        end
    endtask

    virtual task body();
        random_traffic(40);
        env.wait_idle();
        env.reset_dut(3);
        random_traffic(40);
        env.wait_idle();

        // Mid-TLP on the input, with and without gaps
        for (int i = 0; i < 4; i++) begin
            env.cfg.valid_pct = (i % 2) ? 50 : 100;
            send(tlp(pcie_pkg::TLP_MWR, i % 2, 64));
            wait_mid_input();
            tick($urandom_range(1, 6));
            env.reset_dut($urandom_range(1, 4), 1);
            random_traffic(20);
            env.wait_idle();
        end
        env.cfg.valid_pct = 100;

        // Output buffer full
        env.sink.hold_low = 1;
        for (int i = 0; i < 3; i++) send(tlp(pcie_pkg::TLP_MWR, 0, 2 * N));
        tick(30);
        env.reset_dut(2, 1);
        env.sink.hold_low = 0;
        random_traffic(20);
        env.wait_idle();

        // During random traffic with backpressure
        env.sink.ready_pct = 60;
        for (int i = 0; i < 6; i++) begin
            // The outer fork confines `disable fork` to the traffic process.
            fork begin
                fork
                    random_traffic(30);
                join_none
                tick($urandom_range(20, 200));
                env.reset_dut($urandom_range(1, 3), 1);
                disable fork;
            end join
            random_traffic(10);
            env.wait_idle();
        end
    endtask

endclass
