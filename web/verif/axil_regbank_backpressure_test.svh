//==============================================================================
//  Test:         axil_regbank_backpressure_test
//  Intent:       Response-channel backpressure.
//                - BREADY held low: BVALID and BRESP stay stable (protocol
//                  checker), and the block accepts exactly two writes (one
//                  in the response register, one held) before deasserting
//                  AWREADY/WREADY, as documented in docs/axil_regbank.md.
//                  The same for reads with RREADY low.
//                - Everything drains once READY returns.
//                - Random BREADY/RREADY duty cycles under pipelined traffic.
//==============================================================================

class axil_regbank_backpressure_test extends axil_regbank_base_test;

    localparam int unsigned STALL_CYCLES = 20;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    // Issues `n` requests of one kind with the response READY held low and
    // counts how many the block accepts.
    protected task stalled_burst(axil_kind_e kind, int unsigned n);
        int unsigned accepted = 0;
        int unsigned done0    = env.drv.num_completed;
        bit          resp_valid;

        if (kind == AXIL_WRITE) env.cfg.bready_pct = 0;
        else                    env.cfg.rready_pct = 0;
        tick(2);

        repeat (n) begin
            int unsigned i = $urandom_range(0, NUM_REGS - 1);
            env.drv.put(axil_txn::make(env.cfg, kind, reg_addr(i), 64'(rand_data())));
        end
        repeat (STALL_CYCLES) begin
            tick();
            if (kind == AXIL_WRITE) begin
                if (env.vif.cb.awvalid && env.vif.cb.awready) accepted++;
                resp_valid = env.vif.cb.bvalid;
            end else begin
                if (env.vif.cb.arvalid && env.vif.cb.arready) accepted++;
                resp_valid = env.vif.cb.rvalid;
            end
        end

        void'(ip_report::check(accepted == 2, "TEST",
              $sformatf("%s with response stalled: %0d requests accepted, expected 2",
                        kind.name(), accepted)));
        void'(ip_report::check(resp_valid && env.drv.num_completed == done0, "TEST",
              $sformatf("%s with response stalled: response valid=%0b, %0d completed",
                        kind.name(), resp_valid, env.drv.num_completed - done0)));

        env.cfg.bready_pct = 100;
        env.cfg.rready_pct = 100;
        env.wait_idle();
    endtask

    virtual task body();
        int unsigned pcts[4] = '{10, 50, 90, 0};

        stalled_burst(AXIL_WRITE, 4);
        stalled_burst(AXIL_READ, 4);

        foreach (pcts[k]) begin
            env.cfg.bready_pct = pcts[k] ? pcts[k] : $urandom_range(5, 95);
            env.cfg.rready_pct = pcts[k] ? pcts[k] : $urandom_range(5, 95);
            ip_report::info("TEST", $sformatf("random traffic, bready=%0d%% rready=%0d%%",
                                              env.cfg.bready_pct, env.cfg.rready_pct));
            random_traffic(200);
            env.wait_idle();
        end
    endtask

endclass
