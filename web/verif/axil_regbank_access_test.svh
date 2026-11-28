//==============================================================================
//  Test:         axil_regbank_access_test
//  Intent:       Per-bit access types (WRITE_MASK). For RW, MIXED, and RO
//                registers: writes affect only writable bits; read-only bits
//                follow reg_hw_i, including when reg_hw_i changes without a
//                write; AxPROT has no effect on any access.
//==============================================================================

class axil_regbank_access_test extends axil_regbank_base_test;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        logic [DATA_W-1:0] patterns[4] = '{'0, '1, {(DATA_W/4){4'b0101}}, {(DATA_W/4){4'b1010}}};

        for (int unsigned i = 0; i < NUM_REGS; i++) begin
            foreach (patterns[p]) begin
                set_hw(i, ~patterns[p]);
                write_reg(i, patterns[p]);
                check_read(i, $sformatf("pattern %0d", p));
            end
            // Hardware input changes while the software value is held.
            set_hw(i, rand_data());
            check_read(i, "hw change");
        end

        // Every AxPROT value, on reads and writes.
        for (int unsigned prot = 0; prot < 8; prot++) begin
            int unsigned i = $urandom_range(0, NUM_REGS - 1);
            write_at(reg_addr(i), rand_data(), '1, 3'(prot));
            check_read_at(reg_addr(i), $sformatf("prot=%0d", prot), 3'(prot));
        end
    endtask

endclass
