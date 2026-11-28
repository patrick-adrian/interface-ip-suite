//==============================================================================
//  Test:         axil_regbank_smoke_test
//  Intent:       Basic write/read-back on every access type with zero bus
//                delays: a quick sanity check that the bank is alive.
//==============================================================================

class axil_regbank_smoke_test extends axil_regbank_base_test;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        env.cfg.zero_delay_pct = 100;
        env.cfg.idle_garbage   = 0;

        for (int unsigned i = 0; i < NUM_REGS && i < 8; i++) begin
            write_reg(i, rand_data());
            check_read(i, "smoke");
        end
    endtask

endclass
