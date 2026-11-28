//==============================================================================
//  Test:         pcie_tlp_rx_mps_test
//  Intent:       Max_Payload_Size for every encoding of cfg_max_payload_i:
//                a payload exactly at the limit is accepted and one DW more
//                is an error, for each kind that carries data in bulk (MWr,
//                CplD, MsgD). The reserved encodings 110b and 111b behave as
//                4096 bytes. Read requests are not limited by MPS (their
//                Length is the requested size, not a payload).
//==============================================================================

class pcie_tlp_rx_mps_test extends pcie_tlp_rx_base_test;

    function new(string name, pcie_tlp_rx_env env);
        super.new(name, env);
    endfunction

    virtual task body();
        pcie_tlp_txn t;
        tlp_kind_e   kinds[3] = '{pcie_pkg::TLP_MWR, pcie_pkg::TLP_CPLD, pcie_pkg::TLP_MSGD};
        int unsigned lim;

        for (int enc = 0; enc < 8; enc++) begin
            env.wait_idle();
            env.set_mps(3'(enc));
            lim = 32 << ((enc > 5) ? 5 : enc);      // DW: 128 bytes << encoding
            foreach (kinds[i]) begin
                t = tlp(kinds[i], kinds[i] == pcie_pkg::TLP_MSGD, lim);
                send_expect(t, kinds[i], pcie_pkg::TLP_ERR_NONE, $sformatf("MPS enc %0d at limit", enc));
                if (lim < 1024) begin
                    t = tlp(kinds[i], kinds[i] == pcie_pkg::TLP_MSGD, lim + 1);
                    send_expect(t, kinds[i], pcie_pkg::TLP_ERR_MPS, $sformatf("MPS enc %0d over", enc));
                end
            end
            t = tlp(pcie_pkg::TLP_MRD, 0, 1024);
            send_expect(t, pcie_pkg::TLP_MRD, pcie_pkg::TLP_ERR_NONE, "1024-DW read");
        end
        env.wait_idle();
        env.set_mps(3'd5);
    endtask

endclass
