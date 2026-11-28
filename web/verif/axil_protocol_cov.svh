//==============================================================================
//  Class:        axil_protocol_cov
//  Description:  DUT-independent AXI4-Lite functional coverage, sampled from
//                completed transactions (axil_monitor::done_mbx). DUT-specific
//                coverage (register map, access types) lives with each DUT's
//                testbench.
//==============================================================================

class axil_protocol_cov;

    ip_covergroup cg;

    ip_coverpoint cp_kind;
    ip_coverpoint cp_resp;
    ip_coverpoint x_kind_resp;
    ip_coverpoint cp_aw_w_order;
    ip_coverpoint cp_wstrb;
    ip_coverpoint cp_resp_stall;
    ip_coverpoint x_kind_stall;
    ip_coverpoint cp_req_spacing;

    protected longint unsigned last_addr_cycle[axil_kind_e];
    protected bit              have_last[axil_kind_e];
    protected axil_cfg         cfg;

    // cover_decerr: set when the DUT can return DECERR (e.g. an interconnect
    // with unmapped regions). Otherwise DECERR is not a coverage goal; if it
    // is ever observed it is reported as an undeclared bin.
    function new(axil_cfg cfg, string name = "axil_protocol", bit cover_decerr = 0);
        string kinds[$]  = '{"READ", "WRITE"};
        string resps[$]  = '{"OKAY", "SLVERR"};
        string stalls[$] = '{"NO_STALL", "STALLED"};
        if (cover_decerr) resps.push_back("DECERR");
        this.cfg = cfg;
        cg = new(name);
        cp_kind        = cg.add_point("kind", kinds);
        cp_resp        = cg.add_point("resp", resps);
        x_kind_resp    = cg.add_cross("kind_x_resp", kinds, resps);
        cp_aw_w_order  = cg.add_point("aw_w_order", '{"AW_FIRST", "W_FIRST", "SAME_CYCLE"});
        cp_wstrb       = cg.add_point("wstrb", '{"FULL", "NONE", "SINGLE_BYTE", "PARTIAL"});
        cp_resp_stall  = cg.add_point("resp_stall", stalls);
        x_kind_stall   = cg.add_cross("kind_x_resp_stall", kinds, stalls);
        cp_req_spacing = cg.add_point("request_spacing", '{"BACK_TO_BACK", "GAP"});
    endfunction

    function void sample(axil_txn t);
        string kind  = (t.kind == AXIL_WRITE) ? "WRITE" : "READ";
        string resp  = axil_resp_name(t.resp);
        string stall = (t.resp_cycle > t.resp_valid_cycle) ? "STALLED" : "NO_STALL";

        cp_kind.sample(kind);
        cp_resp.sample(resp);
        x_kind_resp.sample(ip_covergroup::cross_key(kind, resp));
        cp_resp_stall.sample(stall);
        x_kind_stall.sample(ip_covergroup::cross_key(kind, stall));

        if (t.kind == AXIL_WRITE) begin
            if (t.addr_cycle < t.data_cycle)      cp_aw_w_order.sample("AW_FIRST");
            else if (t.addr_cycle > t.data_cycle) cp_aw_w_order.sample("W_FIRST");
            else                                  cp_aw_w_order.sample("SAME_CYCLE");
            cp_wstrb.sample(strb_class(t.strb));
        end

        if (have_last[t.kind])
            cp_req_spacing.sample((t.addr_cycle - last_addr_cycle[t.kind] == 1) ? "BACK_TO_BACK" : "GAP");
        have_last[t.kind]       = 1'b1;
        last_addr_cycle[t.kind] = t.addr_cycle;
    endfunction

    protected function string strb_class(logic [7:0] strb);
        logic [7:0] full = cfg.strb_mask();
        if (strb == full)        return "FULL";
        if (strb == '0)          return "NONE";
        if ($countones(strb) == 1) return "SINGLE_BYTE";
        return "PARTIAL";
    endfunction

endclass
