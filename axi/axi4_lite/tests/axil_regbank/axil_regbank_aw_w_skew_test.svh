//==============================================================================
//  Test:         axil_regbank_aw_w_skew_test
//  Intent:       Independent AW and W channels. Each write is presented with
//                every combination of AW and W delay in [0, MAX_SKEW], so
//                the address arrives first, the data arrives first, or both
//                arrive together. Then pipelined writes with random skew let
//                the next AW arrive while the previous W is still pending.
//==============================================================================

class axil_regbank_aw_w_skew_test extends axil_regbank_base_test;

    localparam int unsigned MAX_SKEW = 6;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        axil_txn t;

        for (int unsigned aw = 0; aw <= MAX_SKEW; aw++) begin
            for (int unsigned w = 0; w <= MAX_SKEW; w++) begin
                int unsigned i = $urandom_range(0, NUM_REGS - 1);
                write_at(reg_addr(i), rand_data(), '1, 3'b000, aw, w);
                check_read(i, $sformatf("aw_delay=%0d w_delay=%0d", aw, w));
            end
        end

        // Pipelined: requests are queued without waiting; the scoreboard
        // checks each response.
        env.cfg.zero_delay_pct = 30;
        env.cfg.addr_delay_max = MAX_SKEW;
        env.cfg.data_delay_max = MAX_SKEW;
        env.cfg.write_pct      = 100;
        repeat (200) begin
            t = new_txn();
            t.set_addr_range(0, mapped_bytes() - 1);
            if (!t.randomize())
                ip_report::fatal("TEST", "randomize failed");
            env.drv.put(t);
        end
        env.wait_idle();
    endtask

endclass
