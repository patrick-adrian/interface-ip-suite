//==============================================================================
//  Class:        axil_regbank_cov
//  Description:  Register-bank functional coverage: which registers and
//                access types were exercised, strobe patterns per access
//                type, and read/write hazards on the same register.
//==============================================================================

class axil_regbank_cov;

    ip_covergroup cg;

    ip_coverpoint cp_wr_reg;
    ip_coverpoint cp_rd_reg;
    ip_coverpoint cp_wr_kind;
    ip_coverpoint cp_rd_kind;
    ip_coverpoint x_wr_kind_strb;
    ip_coverpoint cp_hazard;

    function new();
        string regs[$];
        string kinds[$] = '{"RW", "MIXED", "RO", "UNMAPPED"};
        string strbs[$] = '{"FULL", "NONE", "SINGLE_BYTE", "PARTIAL"};

        for (int unsigned i = 0; i < NUM_REGS; i++) regs.push_back($sformatf("REG%0d", i));
        regs.push_back("UNMAPPED");

        cg = new("axil_regbank");
        cp_wr_reg      = cg.add_point("write_register", regs);
        cp_rd_reg      = cg.add_point("read_register", regs);
        cp_wr_kind     = cg.add_point("write_access_type", kinds);
        cp_rd_kind     = cg.add_point("read_access_type", kinds);
        x_wr_kind_strb = cg.add_cross("write_access_type_x_strb", kinds, strbs);
        cp_hazard      = cg.add_point("same_register_hazard",
                                      '{"READ_WRITE_SAME_CYCLE", "READ_AFTER_WRITE_NEXT_CYCLE"});
    endfunction

    static function string kind_name(bit hit, int unsigned idx);
        if (!hit) return "UNMAPPED";
        case (reg_kind(idx))
            REG_MIXED: return "MIXED";
            REG_RO:    return "RO";
            default:   return "RW";
        endcase
    endfunction

    static function string strb_class(logic [DATA_BYTES-1:0] strb);
        if (strb == '1)              return "FULL";
        if (strb == '0)              return "NONE";
        if ($countones(strb) == 1)   return "SINGLE_BYTE";
        return "PARTIAL";
    endfunction

    function void sample(axil_txn t, bit hit, int unsigned idx);
        string reg_bin = hit ? $sformatf("REG%0d", idx) : "UNMAPPED";
        string kind    = kind_name(hit, idx);
        if (t.kind == AXIL_WRITE) begin
            cp_wr_reg.sample(reg_bin);
            cp_wr_kind.sample(kind);
            x_wr_kind_strb.sample(ip_covergroup::cross_key(kind, strb_class(t.strb[DATA_BYTES-1:0])));
        end else begin
            cp_rd_reg.sample(reg_bin);
            cp_rd_kind.sample(kind);
        end
    endfunction

endclass
