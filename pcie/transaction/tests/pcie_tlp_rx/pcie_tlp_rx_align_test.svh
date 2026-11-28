//==============================================================================
//  Test:         pcie_tlp_rx_align_test
//  Intent:       Payload realignment for every combination of header size
//                (3 or 4 DW), TLP Digest (absent or present), and payload
//                length from 1 DW to three beats plus two, and 1023 and 1024
//                DW. This reaches every lane of the last payload DW, the
//                flush cycle, and the hold register. The pass runs back to
//                back, then again with gaps inside TLPs and random TREADY.
//                TLPs without payload are included for both header sizes.
//==============================================================================

class pcie_tlp_rx_align_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    protected task one_pass(string tag);
        pcie_tlp_txn t;
        int unsigned lens[$];
        for (int l = 1; l <= 3 * N + 2; l++) lens.push_back(l);
        lens.push_back(1023);
        lens.push_back(1024);

        for (int h = 0; h < 2; h++) begin
            for (int td = 0; td < 2; td++) begin
                foreach (lens[i]) begin
                    // 4-DW MWr and MsgD, 3-DW MWr and CplD
                    t = tlp((lens[i] % 3 == 0) ? (h ? pcie_pkg::TLP_MSGD : pcie_pkg::TLP_CPLD)
                                               : pcie_pkg::TLP_MWR, h, lens[i]);
                    t.td = td;
                    send_expect(t, t.kind(), pcie_pkg::TLP_ERR_NONE,
                                $sformatf("%s H%0d TD%0d L%0d", tag, h ? 4 : 3, td, lens[i]));
                end
                t = tlp(h ? pcie_pkg::TLP_MSG : pcie_pkg::TLP_CPL, h, 1);
                t.td = td;
                send_expect(t, t.kind(), pcie_pkg::TLP_ERR_NONE, {tag, " no payload"});
                t = tlp(pcie_pkg::TLP_MRD, h, $urandom_range(1, 1024));
                t.td = td;
                send_expect(t, pcie_pkg::TLP_MRD, pcie_pkg::TLP_ERR_NONE, {tag, " read"});
            end
        end
    endtask

    virtual task body();
        one_pass("back-to-back");
        env.wait_idle();

        env.cfg.valid_pct   = 60;
        env.cfg.tlp_gap_pct = 30;
        env.sink.ready_pct  = 70;
        one_pass("gaps");
    endtask

endclass
