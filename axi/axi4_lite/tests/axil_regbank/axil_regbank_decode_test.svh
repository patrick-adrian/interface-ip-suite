//==============================================================================
//  Test:         axil_regbank_decode_test
//  Intent:       Address decode.
//                - Unmapped addresses (word index >= NUM_REGS) complete with
//                  SLVERR, read data zero, and no side effects on any
//                  register or reg_wr_o/reg_rd_o.
//                - The first unmapped word and the top of the address space
//                  do not alias onto mapped registers.
//                - Unaligned addresses: byte-offset bits are ignored, and
//                  WSTRB alone selects the byte lanes written.
//==============================================================================

class axil_regbank_decode_test extends axil_regbank_base_test;

    function new(string name, axil_regbank_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        logic [63:0] addrs[$];
        logic [63:0] a;

        for (int unsigned i = 0; i < NUM_REGS; i++) write_reg(i, rand_data());

        if (mapped_bytes() >= space_bytes()) begin
            ip_report::info("TEST", "no unmapped addresses in this configuration");
        end else begin
            addrs.push_back(mapped_bytes());
            addrs.push_back(space_bytes() - DATA_BYTES);
            addrs.push_back(space_bytes() - 1);
            repeat (20) addrs.push_back(64'($urandom_range(int'(mapped_bytes()), int'(space_bytes() - 1))));
            foreach (addrs[k]) begin
                write_at(addrs[k], rand_data());
                check_read_at(addrs[k], "unmapped");
            end
            check_all_regs("after unmapped accesses");
        end

        // Unaligned accesses to mapped registers, with strobes only on lanes
        // at or above the byte offset.
        for (int unsigned i = 0; i < NUM_REGS; i++) begin
            for (int unsigned off = 1; off < DATA_BYTES; off++) begin
                logic [DATA_BYTES-1:0] strb = DATA_BYTES'($urandom) & ~DATA_BYTES'((1 << off) - 1);
                a = reg_addr(i) + 64'(off);
                write_at(a, rand_data(), strb);
                check_read_at(a, "unaligned");
                check_read(i, "unaligned, aligned read-back");
            end
        end
    endtask

endclass
