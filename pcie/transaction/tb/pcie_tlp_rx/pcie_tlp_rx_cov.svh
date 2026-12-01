//==============================================================================
//  Class:        pcie_tlp_rx_cov
//  Description:  Parser functional coverage: kinds and error codes produced,
//                the realignment cases (header size x digest x lane of the
//                last payload DW), payload length classes, Max_Payload_Size
//                boundaries, the kinds of size errors, the optional-check
//                rules, stream timing, and reset scenarios.
//==============================================================================

class pcie_tlp_rx_cov;

    ip_covergroup cg;

    ip_coverpoint cp_kind;
    ip_coverpoint cp_err;
    ip_coverpoint x_shape_last_lane;
    ip_coverpoint cp_no_payload_shape;
    ip_coverpoint cp_payload_len;
    ip_coverpoint cp_mps;
    ip_coverpoint cp_size_err;
    ip_coverpoint cp_truncated;
    ip_coverpoint cp_opt_rule;
    ip_coverpoint cp_out_stall;
    ip_coverpoint cp_in_timing;
    ip_coverpoint cp_reset;

    function new();
        string kinds[$];
        string errs[$];
        string shapes[$] = '{"H3_TD0", "H3_TD1", "H4_TD0", "H4_TD1"};
        string lanes[$];
        string lens[$];
        string mps[$];

        for (int k = 0; k < PCIE_TLP_NUM_KINDS; k++) kinds.push_back(pcie_tlp_kind_name(tlp_kind_e'(k)));
        for (int e = 0; e <= int'(pcie_pkg::TLP_ERR_4KB); e++) begin
            if (!CHECK_OPTIONAL && e >= int'(pcie_pkg::TLP_ERR_IO_CFG)) continue;
            errs.push_back(pcie_tlp_err_name(tlp_err_e'(e)));
        end
        for (int i = 0; i < N; i++) lanes.push_back($sformatf("LAST_LANE%0d", i));
        lens = '{"LEN_1", "LEN_BEAT", "LEN_BEAT_PLUS", "LEN_MULTI_ALIGNED", "LEN_MULTI_UNALIGNED", "LEN_1024"};
        if (N > 2) lens.push_back("LEN_LT_BEAT");
        for (int m = 0; m <= 5; m++) mps.push_back($sformatf("MPS%0d_AT_LIMIT", m));
        for (int m = 0; m <= 4; m++) mps.push_back($sformatf("MPS%0d_OVER", m));
        mps.push_back("MPS6_RESERVED_LEN1024");
        mps.push_back("MPS7_RESERVED_LEN1024");

        cg = new("pcie_tlp_rx");
        cp_kind             = cg.add_point("output_kind", kinds);
        cp_err              = cg.add_point("output_error", errs);
        x_shape_last_lane   = cg.add_cross("shape_x_last_payload_lane", shapes, lanes);
        cp_no_payload_shape = cg.add_point("no_payload_shape", shapes);
        cp_payload_len      = cg.add_point("payload_length", lens);
        cp_mps              = cg.add_point("max_payload_size", mps);
        cp_size_err         = cg.add_point("size_error",
                                           '{"SHORT_BY_1", "SHORT_BY_MORE", "LONG_BY_1", "LONG_BY_MORE",
                                             "DIGEST_MISSING", "NO_DATA_EXTRA_DW"});
        cp_truncated        = cg.add_point("truncated_after", '{"1_DW", "2_DW", "3_DW_OF_4"});
        cp_opt_rule         = cg.add_point("optional_rule",
                                           '{"IOCFG_TC", "IOCFG_ATTR", "IOCFG_AT_NOT_CHECKED", "IOCFG_LENGTH",
                                             "IOCFG_LAST_BE", "BE_LEN1_LAST_NONZERO", "BE_FIRST_ZERO",
                                             "BE_LAST_ZERO", "BE_FIRST_NONCONTIG", "BE_LAST_NONCONTIG",
                                             "BE_QW_ALIGNED_NONCONTIG_OK", "BE_ST_NOT_CHECKED",
                                             "KB_CROSS", "KB_END_AT_PAGE"});
        cp_out_stall        = cg.add_point("output_stall", '{"STALLED", "NOT_STALLED"});
        cp_in_timing        = cg.add_point("input_timing", '{"CONTIGUOUS", "GAPS_INSIDE", "BACK_TO_BACK"});
        cp_reset            = cg.add_point("reset", '{"IDLE", "INPUT_MID_TLP", "OUTPUT_PENDING"});
    endfunction

    function string len_class(int unsigned l);
        if (l == 1)                 return "LEN_1";
        if (l == 1024)              return "LEN_1024";
        if (l < N)                  return "LEN_LT_BEAT";
        if (l == N)                 return "LEN_BEAT";
        if (l < 2 * N)              return "LEN_BEAT_PLUS";
        if (l % N == 0)             return "LEN_MULTI_ALIGNED";
        return "LEN_MULTI_UNALIGNED";
    endfunction

    function void sample(pcie_tlp_pkt p, pcie_tlp_rx_out o, pcie_tlp_rx_exp e,
                         logic [2:0] mps_enc, bit back_to_back);
        string shape = $sformatf("H%0d_TD%0d", e.hdr_dw, e.td);
        int    delta;

        cp_kind.sample(pcie_tlp_kind_name(o.kind));
        cp_err.sample(pcie_tlp_err_name(o.err));
        foreach (e.opt_rules[i]) cp_opt_rule.sample(e.opt_rules[i]);
        cp_out_stall.sample(o.stalled ? "STALLED" : "NOT_STALLED");
        if (back_to_back)                                cp_in_timing.sample("BACK_TO_BACK");
        if (p.end_cycle - p.start_cycle + 1 > p.beats)   cp_in_timing.sample("GAPS_INSIDE");
        else                                             cp_in_timing.sample("CONTIGUOUS");

        if (!pcie_tlp_is_defined(e.kind)) return;

        // Size of a TLP that passes the size checks
        if (e.total_dw == e.exp_total && e.len_dw <= e.mps_dw) begin
            if (e.lp > 0) begin
                x_shape_last_lane.sample(ip_covergroup::cross_key(
                    shape, $sformatf("LAST_LANE%0d", (e.hdr_dw + e.lp - 1) % N)));
                cp_payload_len.sample(len_class(e.lp));
            end else begin
                cp_no_payload_shape.sample(shape);
            end
        end

        if (e.lp > 0) begin
            if (e.len_dw == e.mps_dw)
                cp_mps.sample(mps_enc >= 6 ? $sformatf("MPS%0d_RESERVED_LEN1024", mps_enc)
                                           : $sformatf("MPS%0d_AT_LIMIT", mps_enc));
            else if (e.len_dw > e.mps_dw)
                cp_mps.sample($sformatf("MPS%0d_OVER", mps_enc));
        end

        if (e.err == pcie_pkg::TLP_ERR_TRUNCATED) begin
            if (e.total_dw == 3) cp_truncated.sample("3_DW_OF_4");
            else                 cp_truncated.sample($sformatf("%0d_DW", e.total_dw));
        end

        if (e.err == pcie_pkg::TLP_ERR_LENGTH) begin
            delta = int'(e.total_dw) - int'(e.exp_total);
            if (e.lp == 0 && delta > 0)                            cp_size_err.sample("NO_DATA_EXTRA_DW");
            else if (e.td && delta == -1)                          cp_size_err.sample("DIGEST_MISSING");
            else if (delta == -1)                                  cp_size_err.sample("SHORT_BY_1");
            else if (delta < -1)                                   cp_size_err.sample("SHORT_BY_MORE");
            else if (delta == 1)                                   cp_size_err.sample("LONG_BY_1");
            else                                                   cp_size_err.sample("LONG_BY_MORE");
        end
    endfunction

endclass
