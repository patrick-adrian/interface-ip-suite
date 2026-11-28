//==============================================================================
//  Class:        axil_regbank_base_test
//  Description:  Base class for axil_regbank tests. run() resets the DUT,
//                calls the test's body(), waits for all traffic to be
//                checked, and prints the pass/fail summary. Tests override
//                body() only.
//
//  Two independent oracles:
//    - The scoreboard checks every transaction against axil_regbank_model.
//    - Directed tests use blocking helpers (write_reg/read_reg/check_read)
//      backed by a per-test shadow of the expected register values, so
//      directed expectations do not depend on the scoreboard's model.
//==============================================================================

class axil_regbank_base_test;

    string             name;
    axil_regbank_env   env;

    // Directed-test shadow: software-written bits and hardware input values.
    logic [DATA_W-1:0] shadow_sw [NUM_REGS];
    logic [DATA_W-1:0] shadow_hw [NUM_REGS];

    function new(string name, axil_regbank_env env);
        this.name = name;
        this.env  = env;
        reset_shadow();
        foreach (shadow_hw[i]) shadow_hw[i] = '0;
    endfunction

    virtual task body();
        ip_report::fatal("TEST", "body() must be overridden");
    endtask

    task run();
        ip_report::info("TEST", $sformatf("%s: seed=%0d DATA_W=%0d NUM_REGS=%0d ADDR_W=%0d",
                                          name, ip_report::get_seed(), DATA_W, NUM_REGS, ADDR_W));
        fork watchdog(); join_none
        env.run();
        env.reset_dut();
        body();
        env.wait_idle();
        if (!env.report(name)) $fatal(1, "%s failed", name);
    endtask

    // Hard limit on test length (+MAX_CYCLES=<n>), so a hung test fails
    // instead of running forever.
    protected task watchdog();
        int unsigned max_cycles = 2_000_000;
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        repeat (max_cycles) `IP_WAIT_CLK(env.vif);
        ip_report::fatal("WATCHDOG", $sformatf("%s exceeded %0d cycles", name, max_cycles));
    endtask

    //--------------------------------------------------------------------------
    // Shadow model for directed tests
    //--------------------------------------------------------------------------
    function void reset_shadow();
        for (int unsigned i = 0; i < NUM_REGS; i++) shadow_sw[i] = reg_reset_val(i);
    endfunction

    function logic [DATA_W-1:0] shadow_value(int unsigned idx);
        logic [DATA_W-1:0] m = reg_write_mask(idx);
        return (shadow_sw[idx] & m) | (shadow_hw[idx] & ~m);
    endfunction

    // Address decode as specified: byte-offset bits are ignored and word
    // indices at or beyond NUM_REGS are unmapped.
    function bit shadow_decode(logic [63:0] addr, output int unsigned idx);
        logic [63:0] word = addr / DATA_BYTES;
        idx = int'(word);
        return word < 64'(NUM_REGS);
    endfunction

    //--------------------------------------------------------------------------
    // Helpers
    //--------------------------------------------------------------------------
    function logic [63:0] reg_addr(int unsigned idx);
        return 64'(idx) * DATA_BYTES;
    endfunction

    // Bytes covered by the address space (2**ADDR_W) and by registers.
    function logic [63:0] space_bytes();
        return 64'd1 << ADDR_W;
    endfunction

    function logic [63:0] mapped_bytes();
        return 64'(NUM_REGS) * DATA_BYTES;
    endfunction

    function logic [DATA_W-1:0] rand_data();
        return DATA_W'({$urandom, $urandom});
    endfunction

    task reset_dut(int unsigned cycles = 5);
        env.wait_idle();
        env.reset_dut(cycles);
        reset_shadow();
    endtask

    task set_hw(int unsigned idx, logic [DATA_W-1:0] value);
        env.wait_idle();
        env.set_hw(idx, value);
        shadow_hw[idx] = value;
    endtask

    task issue(axil_txn t);
        env.drv.put(t);
        env.drv.wait_done(t);
    endtask

    // Blocking write at any address. Checks the response (OKAY when mapped,
    // SLVERR otherwise) and updates the shadow.
    task write_at(logic [63:0] addr, logic [DATA_W-1:0] data,
                  logic [DATA_BYTES-1:0] strb = '1, logic [2:0] prot = 3'b000,
                  int unsigned addr_delay = 0, int unsigned data_delay = 0);
        axil_txn           t;
        int unsigned       idx;
        bit                hit = shadow_decode(addr, idx);
        logic [DATA_W-1:0] we;
        logic [1:0]        exp_resp = hit ? AXIL_OKAY : AXIL_SLVERR;

        t = axil_txn::make(env.cfg, AXIL_WRITE, addr, 64'(data), 8'(strb), addr_delay, data_delay);
        t.prot = prot;
        issue(t);
        void'(ip_report::check(t.resp === exp_resp, "TEST",
              $sformatf("write %h: response %s, expected %s", addr,
                        axil_resp_name(t.resp), axil_resp_name(exp_resp))));
        if (hit) begin
            for (int b = 0; b < DATA_BYTES; b++) we[b*8 +: 8] = {8{strb[b]}};
            shadow_sw[idx] = (shadow_sw[idx] & ~we) | (data & we);
        end
    endtask

    // Blocking read at any address, checked against the shadow (or against
    // SLVERR with zero data when unmapped).
    task check_read_at(logic [63:0] addr, string what = "", logic [2:0] prot = 3'b000,
                       int unsigned addr_delay = 0);
        axil_txn           t;
        int unsigned       idx;
        bit                hit = shadow_decode(addr, idx);
        logic [1:0]        exp_resp = hit ? AXIL_OKAY : AXIL_SLVERR;
        logic [DATA_W-1:0] exp_data = hit ? shadow_value(idx) : '0;

        t = axil_txn::make(env.cfg, AXIL_READ, addr, '0, '0, addr_delay);
        t.prot = prot;
        issue(t);
        void'(ip_report::check(t.resp === exp_resp && t.data[DATA_W-1:0] === exp_data, "TEST",
              $sformatf("%s read %h: got %h (%s), expected %h (%s)", what, addr,
                        t.data[DATA_W-1:0], axil_resp_name(t.resp),
                        exp_data, axil_resp_name(exp_resp))));
    endtask

    task write_reg(int unsigned idx, logic [DATA_W-1:0] data, logic [DATA_BYTES-1:0] strb = '1);
        write_at(reg_addr(idx), data, strb);
    endtask

    task check_read(int unsigned idx, string what = "");
        check_read_at(reg_addr(idx), what);
    endtask

    task check_all_regs(string what = "");
        for (int unsigned i = 0; i < NUM_REGS; i++) check_read(i, what);
    endtask

    // Randomized transaction honoring the current agent config.
    function axil_txn new_txn();
        axil_txn t = new();
        t.configure(env.cfg);
        return t;
    endfunction

    // Waits for one clock edge.
    task tick(int unsigned n = 1);
        repeat (n) `IP_WAIT_CLK(env.vif);
    endtask

    // Pipelined random traffic checked by the scoreboard. Keeps at most
    // max_outstanding transactions in flight. mapped_pct of the addresses
    // fall in registers [reg_lo, reg_hi]; the rest anywhere in the space.
    task random_traffic(int unsigned n, int unsigned max_outstanding = 8,
                        int unsigned mapped_pct = 85,
                        int unsigned reg_lo = 0, int unsigned reg_hi = NUM_REGS - 1);
        axil_txn     t;
        logic [63:0] lo, hi;
        for (int unsigned k = 0; k < n; k++) begin
            while (env.drv.outstanding() >= max_outstanding) tick();
            if ($urandom_range(0, 99) < mapped_pct) begin
                lo = reg_addr(reg_lo);
                hi = reg_addr(reg_hi) + DATA_BYTES - 1;
            end else begin
                lo = 0;
                hi = space_bytes() - 1;
            end
            t = new_txn();
            t.set_addr_range(lo, hi);
            if (!t.randomize())
                ip_report::fatal("TEST", "randomize failed");
            env.drv.put(t);
        end
    endtask

    // Random reg_hw_i values on every register (waits for idle first).
    task randomize_hw();
        for (int unsigned i = 0; i < NUM_REGS; i++) set_hw(i, rand_data());
    endtask

endclass
