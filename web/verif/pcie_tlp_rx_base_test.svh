//==============================================================================
//  Class:        pcie_tlp_rx_base_test
//  Description:  Base class for pcie_tlp_rx tests. run() resets the DUT,
//                calls the test's body(), waits for every TLP to be checked,
//                and prints the pass/fail summary. Tests override body() only.
//
//  Two independent oracles:
//    - The scoreboard checks every parsed TLP against pcie_tlp_rx_model.
//    - Directed tests attach the expected kind and error code to each TLP
//      (send_expect), stated by the test from the specification, so their
//      expectations do not depend on the model.
//==============================================================================

class pcie_tlp_rx_base_test;

    string           name;
    pcie_tlp_rx_env  env;
    int unsigned     max_in_flight = 32;

    function new(string name, pcie_tlp_rx_env env);
        this.name = name;
        this.env  = env;
    endfunction

    virtual task body();
        ip_report::fatal("TEST", "body() must be overridden");
    endtask

    task run();
        ip_report::info("TEST", $sformatf("%s: seed=%0d DATA_W=%0d CHECK_OPTIONAL=%0b",
                                          name, ip_report::get_seed(), DATA_W, CHECK_OPTIONAL));
        fork watchdog(); join_none
        env.run();
        env.reset_dut();
        body();
        env.wait_idle();
        if (!env.report(name)) $fatal(1, "%s failed", name);
    endtask

    // Hard limit on test length (+MAX_CYCLES=<n>).
    protected task watchdog();
        int unsigned max_cycles = 3_000_000;
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        repeat (max_cycles) `IP_WAIT_CLK(env.vif);
        ip_report::fatal("WATCHDOG", $sformatf("%s exceeded %0d cycles", name, max_cycles));
    endtask

    //--------------------------------------------------------------------------
    // Helpers
    //--------------------------------------------------------------------------
    task tick(int unsigned n = 1);
        repeat (n) `IP_WAIT_CLK(env.vif);
    endtask

    function int unsigned mps_dw();
        return env.model.mps_limit_dw(env.mps_enc);
    endfunction

    // Expected code for a rule the specification makes optional.
    function tlp_err_e opt(tlp_err_e e);
        return CHECK_OPTIONAL ? e : pcie_pkg::TLP_ERR_NONE;
    endfunction

    function pcie_tlp_txn tlp(tlp_kind_e k, bit hdr4 = 0, int unsigned len = 1);
        return pcie_tlp_txn::create(k, hdr4, len);
    endfunction

    // Queues a TLP, keeping at most max_in_flight unsent.
    task send(pcie_tlp_txn t);
        while (env.drv.outstanding() >= max_in_flight) tick();
        env.drv.put(t);
    endtask

    task send_expect(pcie_tlp_txn t, tlp_kind_e k, tlp_err_e e, string note = "");
        t.has_expect = 1'b1;
        t.exp_kind   = k;
        t.exp_err    = e;
        if (note != "") t.note = note;
        send(t);
    endtask

    //--------------------------------------------------------------------------
    // Malformations, by the rule they break. Return 0 when the TLP's kind
    // cannot break that rule.
    //--------------------------------------------------------------------------
    static function logic [3:0] noncontig_first_be();
        logic [3:0] v[7] = '{4'b0001, 4'b0010, 4'b0011, 4'b0100, 4'b0101, 4'b0110, 4'b0111};
        return v[$urandom_range(0, 6)];
    endfunction

    static function logic [3:0] noncontig_last_be();
        logic [3:0] v[7] = '{4'b0010, 4'b0100, 4'b0101, 4'b0110, 4'b1000, 4'b1010, 4'b1100};
        return v[$urandom_range(0, 6)];
    endfunction

    function bit inject(pcie_tlp_txn t, tlp_err_e e);
        tlp_kind_e   k = t.kind();
        bit          is_mem = k inside {pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK, pcie_pkg::TLP_MWR,
                                        pcie_pkg::TLP_DMWR};
        bit          is_iocfg = k inside {pcie_pkg::TLP_IORD, pcie_pkg::TLP_IOWR,
                                          pcie_pkg::TLP_CFGRD0, pcie_pkg::TLP_CFGWR0,
                                          pcie_pkg::TLP_CFGRD1, pcie_pkg::TLP_CFGWR1};
        int unsigned body_dw = t.payload.size() + (t.td ? 1 : 0);
        int unsigned len, dw_off;
        logic [2:0]  f;
        logic [4:0]  ty;
        logic [63:0] a;

        case (e)
            pcie_pkg::TLP_ERR_PREFIX: begin
                t.set_fmt_type(3'b100, 5'($urandom));
            end
            pcie_pkg::TLP_ERR_FMT_TYPE: begin
                do begin
                    f  = 3'($urandom);
                    ty = 5'($urandom);
                end while (f == 3'b100 || pcie_tlp_decode_kind(f, ty) != pcie_pkg::TLP_UNDEF);
                t.set_fmt_type(f, ty);
            end
            pcie_pkg::TLP_ERR_TRUNCATED: begin
                t.truncate_to = $urandom_range(1, t.hdr_dws() - 1);
            end
            pcie_pkg::TLP_ERR_MPS: begin
                if (!t.has_data() || env.mps_enc >= 5) return 0;
                len = $urandom_range(mps_dw() + 1, (2 * mps_dw() < 1024) ? 2 * mps_dw() : 1024);
                t.set_len(len);
                t.fill_payload(len);
            end
            pcie_pkg::TLP_ERR_LENGTH: begin
                if (body_dw == 0 || $urandom_range(0, 1)) t.size_adjust = $urandom_range(1, 3);
                else                                      t.size_adjust = -int'($urandom_range(1, (body_dw < 3) ? body_dw : 3));
            end
            pcie_pkg::TLP_ERR_IO_CFG: begin
                if (!is_iocfg) return 0;
                case ($urandom_range(0, 3))
                    0: t.tc      = 3'($urandom_range(1, 7));
                    1: t.attr    = 2'($urandom_range(1, 3));
                    2: begin
                        len = $urandom_range(2, 4);
                        t.set_len(len);
                        if (t.has_data()) t.fill_payload(len);
                    end
                    default: t.hdr_dw[1][7:4] = 4'($urandom_range(1, 15));
                endcase
            end
            pcie_pkg::TLP_ERR_BYTE_EN: begin
                if (!is_mem || t.be_is_st()) return 0;
                len = t.len_dw();
                if (len == 1) begin
                    t.hdr_dw[1][7:4] = 4'($urandom_range(1, 15));
                end else begin
                    case ((len == 2 && t.addr()[2] == 1'b0) ? $urandom_range(0, 1) : $urandom_range(0, 3))
                        0:       t.hdr_dw[1][3:0] = 4'b0000;
                        1:       t.hdr_dw[1][7:4] = 4'b0000;
                        2:       t.hdr_dw[1][3:0] = noncontig_first_be();
                        default: t.hdr_dw[1][7:4] = noncontig_last_be();
                    endcase
                end
            end
            pcie_pkg::TLP_ERR_4KB: begin
                if (!is_mem || t.len_dw() < 2) return 0;
                len    = t.len_dw();
                dw_off = $urandom_range(1024 - len + 1, 1023);
                a      = t.addr();
                a[11:0] = 12'(dw_off * 4);
                t.set_addr(a, t.th ? 2'($urandom) : 2'b00);
                t.pick_bes(len, 1'b1);
            end
            default: ;
        endcase
        return 1;
    endfunction

    // Applies one randomly chosen malformation that fits the TLP.
    function void inject_random(pcie_tlp_txn t);
        repeat (20) begin
            if (inject(t, tlp_err_e'($urandom_range(1, int'(pcie_pkg::TLP_ERR_4KB))))) return;
        end
        void'(inject(t, pcie_pkg::TLP_ERR_LENGTH));
    endfunction

    // Random TLPs checked by the scoreboard; err_pct percent are malformed.
    task random_traffic(int unsigned n, int unsigned err_pct = 0);
        pcie_tlp_txn t;
        for (int unsigned i = 0; i < n; i++) begin
            t = new();
            t.randomize_legal(env.cfg, mps_dw());
            if ($urandom_range(0, 99) < err_pct) inject_random(t);
            send(t);
        end
    endtask

endclass
