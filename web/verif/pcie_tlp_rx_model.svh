//==============================================================================
//  Class:        pcie_tlp_rx_model
//  Description:  Reference model of pcie_tlp_rx, written from the block
//                specification (docs/pcie_tlp_rx.md), not from the RTL.
//                predict() maps one received TLP (raw DWs) to the parse
//                result the DUT must produce. The optional checks are
//                formulated differently from the RTL (byte-level contiguity,
//                64-bit address arithmetic for the 4-KB rule).
//==============================================================================

class pcie_tlp_rx_exp;

    tlp_kind_e    kind;
    tlp_err_e     err;
    logic [31:0]  hdr[4];
    logic [31:0]  payload[$];

    // Shape, for coverage
    int unsigned  total_dw;     // DWs received
    int unsigned  hdr_dw;       // Header size per Fmt (3 or 4)
    int unsigned  len_dw;       // Length field value (0 read as 1024)
    int unsigned  lp;           // Payload DWs the header announces
    int unsigned  exp_total;    // DWs a well-formed TLP would have
    bit           td;
    int unsigned  mps_dw;
    string        opt_rules[$]; // Optional-check rules that apply (violations and legal edge cases)

endclass

class pcie_tlp_rx_model;

    function int unsigned mps_limit_dw(logic [2:0] mps_enc);
        int unsigned e = (mps_enc > 5) ? 5 : mps_enc;
        return (128 << e) / 4;
    endfunction

    // Enabled bytes of a DW are contiguous and extend to byte 3 (first DW of
    // a multi-DW request) or start at byte 0 (last DW).
    static function bit reaches_top(logic [3:0] be);
        for (int b = 0; b < 3; b++) if (be[b] && !be[b+1]) return 1'b0;
        return 1'b1;
    endfunction

    static function bit starts_at_bottom(logic [3:0] be);
        for (int b = 1; b < 4; b++) if (be[b] && !be[b-1]) return 1'b0;
        return 1'b1;
    endfunction

    function pcie_tlp_rx_exp predict(pcie_tlp_pkt p, logic [2:0] mps_enc);
        pcie_tlp_rx_exp e = new();
        logic [31:0] dw0 = p.dw(0);
        logic [2:0]  fmt = dw0[31:29];
        logic [3:0]  first_be, last_be;
        logic [63:0] addr, last_byte;
        bit          defined, is_mem, is_iocfg, is_st;
        bit          io_bad, be_bad, kb_bad;
        int unsigned avail;

        e.kind     = pcie_tlp_decode_kind(fmt, dw0[28:24]);
        defined    = pcie_tlp_is_defined(e.kind);
        e.total_dw = p.dws.size();
        e.hdr_dw   = fmt[0] ? 4 : 3;
        e.len_dw   = (dw0[9:0] == 0) ? 1024 : int'(dw0[9:0]);
        e.lp       = (defined && fmt[1]) ? e.len_dw : 0;
        e.td       = dw0[15];
        e.exp_total = e.hdr_dw + e.lp + (e.td ? 1 : 0);
        e.mps_dw   = mps_limit_dw(mps_enc);

        // Header sideband: the first four DWs as received, 0 where the TLP
        // was shorter; DW3 is 0 when Fmt gives a 3-DW header.
        for (int i = 0; i < 4; i++) e.hdr[i] = p.dw(i);
        if (!fmt[2] && !fmt[0]) e.hdr[3] = 32'h0;

        // Payload: the announced DWs that were received after the header.
        avail = (e.total_dw > e.hdr_dw) ? e.total_dw - e.hdr_dw : 0;
        for (int i = 0; i < e.lp && i < avail; i++) e.payload.push_back(p.dws[e.hdr_dw + i]);

        // Optional checks (evaluated even when disabled, for coverage)
        first_be = p.dw(1)[3:0];
        last_be  = p.dw(1)[7:4];
        addr     = (e.hdr_dw == 4) ? {p.dw(2), p.dw(3)[31:2], 2'b00} : {32'h0, p.dw(2)[31:2], 2'b00};
        is_mem   = e.kind inside {pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK, pcie_pkg::TLP_MWR,
                                  pcie_pkg::TLP_DMWR};
        is_iocfg = e.kind inside {pcie_pkg::TLP_IORD, pcie_pkg::TLP_IOWR,
                                  pcie_pkg::TLP_CFGRD0, pcie_pkg::TLP_CFGWR0,
                                  pcie_pkg::TLP_CFGRD1, pcie_pkg::TLP_CFGWR1};
        // TH set on a Memory Read or DMWr Request: DW1 bits [7:0] are ST[7:0]
        is_st    = dw0[16] && (e.kind inside {pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK, pcie_pkg::TLP_DMWR});
        io_bad = 0; be_bad = 0; kb_bad = 0;

        if (is_iocfg) begin
            // "Memory, I/O, and Configuration Request Rules": I/O and Configuration
            // Requests. AT is not checked (receivers are not encouraged to).
            if (dw0[22:20] != 0)  begin io_bad = 1; e.opt_rules.push_back("IOCFG_TC"); end
            if (dw0[13:12] != 0)  begin io_bad = 1; e.opt_rules.push_back("IOCFG_ATTR"); end
            if (dw0[11:10] != 0)  e.opt_rules.push_back("IOCFG_AT_NOT_CHECKED");
            if (dw0[9:0] != 1)    begin io_bad = 1; e.opt_rules.push_back("IOCFG_LENGTH"); end
            if (last_be != 0)     begin io_bad = 1; e.opt_rules.push_back("IOCFG_LAST_BE"); end
        end
        if (is_st) begin
            // "First/Last DW Byte Enables Rules": no byte enables to check. Noted
            // when the Steering Tag would break the rules if read as byte enables.
            if ((e.len_dw == 1 && last_be != 0) ||
                (e.len_dw > 1 && (first_be == 0 || last_be == 0)))
                e.opt_rules.push_back("BE_ST_NOT_CHECKED");
        end else if (is_mem || is_iocfg) begin
            // "First/Last DW Byte Enables Rules"
            if (e.len_dw == 1) begin
                if (last_be != 0) begin be_bad = 1; e.opt_rules.push_back("BE_LEN1_LAST_NONZERO"); end
            end else begin
                if (first_be == 0) begin be_bad = 1; e.opt_rules.push_back("BE_FIRST_ZERO"); end
                if (last_be == 0)  begin be_bad = 1; e.opt_rules.push_back("BE_LAST_ZERO"); end
                if (first_be != 0 && last_be != 0) begin
                    if (is_mem && e.len_dw == 2 && addr[2] == 1'b0) begin
                        if (!reaches_top(first_be) || !starts_at_bottom(last_be))
                            e.opt_rules.push_back("BE_QW_ALIGNED_NONCONTIG_OK");
                    end else begin
                        if (!reaches_top(first_be))    begin be_bad = 1; e.opt_rules.push_back("BE_FIRST_NONCONTIG"); end
                        if (!starts_at_bottom(last_be)) begin be_bad = 1; e.opt_rules.push_back("BE_LAST_NONCONTIG"); end
                    end
                end
            end
        end
        if (is_mem) begin
            // "Memory, I/O, and Configuration Request Rules": no access across a 4-KB boundary
            last_byte = addr + 64'(e.len_dw) * 4 - 1;
            if ((addr >> 12) != (last_byte >> 12)) begin
                kb_bad = 1;
                e.opt_rules.push_back("KB_CROSS");
            end else if (last_byte[11:0] == 12'hFFF) begin
                e.opt_rules.push_back("KB_END_AT_PAGE");
            end
        end

        // Error code, lowest applicable code first
        if (e.kind == pcie_pkg::TLP_PREFIX)                    e.err = pcie_pkg::TLP_ERR_PREFIX;
        else if (e.kind == pcie_pkg::TLP_UNDEF)                e.err = pcie_pkg::TLP_ERR_FMT_TYPE;
        else if (e.total_dw < e.hdr_dw)                        e.err = pcie_pkg::TLP_ERR_TRUNCATED;
        else if (fmt[1] && e.len_dw > e.mps_dw)                e.err = pcie_pkg::TLP_ERR_MPS;
        else if (e.total_dw != e.exp_total)                    e.err = pcie_pkg::TLP_ERR_LENGTH;
        else if (CHECK_OPTIONAL && io_bad)                     e.err = pcie_pkg::TLP_ERR_IO_CFG;
        else if (CHECK_OPTIONAL && be_bad)                     e.err = pcie_pkg::TLP_ERR_BYTE_EN;
        else if (CHECK_OPTIONAL && kb_bad)                     e.err = pcie_pkg::TLP_ERR_4KB;
        else                                                   e.err = pcie_pkg::TLP_ERR_NONE;
        return e;
    endfunction

endclass
