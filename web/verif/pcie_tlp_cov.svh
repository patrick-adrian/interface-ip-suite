//==============================================================================
//  Class:        pcie_tlp_cov
//  Description:  DUT-independent TLP coverage, sampled from observed TLPs
//                (pcie_tlp_monitor::pkt_mbx): kinds, header format, DW0
//                attribute fields, message routing, and completion status.
//                DUT-specific coverage (error codes, alignment cases) lives
//                with each DUT's testbench.
//==============================================================================

class pcie_tlp_cov;

    ip_covergroup cg;

    ip_coverpoint cp_kind;
    ip_coverpoint x_kind_hdr;
    ip_coverpoint cp_tc;
    ip_coverpoint cp_attr;
    ip_coverpoint cp_flags;
    ip_coverpoint cp_msg_routing;
    ip_coverpoint cp_cpl_status;

    function new(string name = "pcie_tlp");
        string kinds[$];
        string tcs[$];
        string routes[$];
        for (int k = 0; k < PCIE_TLP_NUM_KINDS; k++) kinds.push_back(pcie_tlp_kind_name(tlp_kind_e'(k)));
        for (int i = 0; i < 8; i++) tcs.push_back($sformatf("TC%0d", i));
        for (int i = 0; i < 8; i++) routes.push_back($sformatf("ROUTE_%03b", i));

        cg = new(name);
        cp_kind        = cg.add_point("kind", kinds);
        // Kinds that exist in both header formats
        x_kind_hdr     = cg.add_cross("kind_x_header_size",
                                      '{"MRD", "MRDLK", "MWR", "FETCHADD", "SWAP", "CAS", "DMWR"},
                                      '{"3DW", "4DW"});
        cp_tc          = cg.add_point("traffic_class", tcs);
        cp_attr        = cg.add_point("attr_ro_ns", '{"00", "01", "10", "11"});
        cp_flags       = cg.add_point("dw0_flags", '{"TD", "EP", "TH", "RSVD_17", "IDO", "T9", "T8"});
        cp_msg_routing = cg.add_point("message_routing", routes);
        cp_cpl_status  = cg.add_point("completion_status", '{"SC", "UR", "RRS", "CA"});
    endfunction

    function void sample(pcie_tlp_pkt p);
        logic [31:0] dw0 = p.dw(0);
        logic [2:0]  fmt = dw0[31:29];
        tlp_kind_e   k   = pcie_tlp_decode_kind(fmt, dw0[28:24]);
        string       kn  = pcie_tlp_kind_name(k);

        cp_kind.sample(kn);
        if (!pcie_tlp_is_defined(k)) return;

        if (k inside {pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK, pcie_pkg::TLP_MWR,
                      pcie_pkg::TLP_FETCHADD, pcie_pkg::TLP_SWAP, pcie_pkg::TLP_CAS,
                      pcie_pkg::TLP_DMWR})
            x_kind_hdr.sample(ip_covergroup::cross_key(kn, fmt[0] ? "4DW" : "3DW"));
        cp_tc.sample($sformatf("TC%0d", dw0[22:20]));
        cp_attr.sample($sformatf("%b", dw0[13:12]));
        if (dw0[15]) cp_flags.sample("TD");
        if (dw0[14]) cp_flags.sample("EP");
        if (dw0[16]) cp_flags.sample("TH");
        if (dw0[17]) cp_flags.sample("RSVD_17");
        if (dw0[18]) cp_flags.sample("IDO");
        if (dw0[23]) cp_flags.sample("T9");
        if (dw0[19]) cp_flags.sample("T8");
        if (k == pcie_pkg::TLP_MSG || k == pcie_pkg::TLP_MSGD)
            cp_msg_routing.sample($sformatf("ROUTE_%03b", dw0[26:24]));
        if (k inside {pcie_pkg::TLP_CPL, pcie_pkg::TLP_CPLD, pcie_pkg::TLP_CPLLK, pcie_pkg::TLP_CPLDLK}) begin
            case (p.dw(1)[15:13])
                3'b000:  cp_cpl_status.sample("SC");
                3'b001:  cp_cpl_status.sample("UR");
                3'b010:  cp_cpl_status.sample("RRS");
                3'b100:  cp_cpl_status.sample("CA");
                default: cp_cpl_status.sample($sformatf("RESERVED_%03b", p.dw(1)[15:13]));
            endcase
        end
    endfunction

endclass
