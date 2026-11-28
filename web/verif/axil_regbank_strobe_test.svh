//==============================================================================
//  Test:         axil_regbank_strobe_test
//  Intent:       WSTRB byte-lane enables. Every register is written with
//                every WSTRB pattern (including all-zero, which must leave
//                the register unchanged yet still complete with OKAY), and
//                read back after each write.
//==============================================================================

class axil_regbank_strobe_test extends axil_regbank_base_test;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        for (int unsigned i = 0; i < NUM_REGS; i++) begin
            set_hw(i, rand_data());
            for (int unsigned s = 0; s < (1 << DATA_BYTES); s++) begin
                write_reg(i, rand_data(), DATA_BYTES'(s));
                check_read(i, $sformatf("strb=%b", DATA_BYTES'(s)));
            end
        end
    endtask

endclass
