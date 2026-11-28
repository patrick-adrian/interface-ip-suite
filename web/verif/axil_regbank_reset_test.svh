//==============================================================================
//  Test:         axil_regbank_reset_test
//  Intent:       Reset values. Every register reads RESET_VAL in its
//                writable bits (and reg_hw_i in the rest) after power-on
//                reset and again after a reset that follows writes.
//                reg_q_o is checked against the model at each idle point.
//  Not covered:  reset asserted while transactions are in flight.
//==============================================================================

class axil_regbank_reset_test extends axil_regbank_base_test;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        check_all_regs("power-on");

        for (int unsigned i = 0; i < NUM_REGS; i++) begin
            write_reg(i, rand_data());
            set_hw(i, rand_data());
        end
        check_all_regs("after writes");
        env.wait_idle();

        reset_dut();
        check_all_regs("after reset");
        env.wait_idle();

        // Reset of different length, back to back with the previous one.
        reset_dut(1);
        reset_dut(17);
        check_all_regs("after repeated reset");
    endtask

endclass
