//==============================================================================
//  Class:        pcie_tlp_txn
//  Description:  One TLP for stimulus: header fields, payload, digest, and
//                optional malformations. pack() produces the DW list the
//                source driver sends.
//
//  Randomization: TLPs are built procedurally with $urandom rather than with
//  randomize(). Legality (byte-enable rules, the 4-KB rule, Max_Payload_Size,
//  fixed fields of I/O and Configuration Requests) couples several fields per
//  kind and reads more clearly as code. It also avoids the Verilator 5.042
//  solver limitations listed in docs/verification_strategy.md. Distributions
//  are shaped through pcie_tlp_cfg.
//==============================================================================

class pcie_tlp_txn;

    static int unsigned next_id = 0;
    int unsigned        id;

    // DW0 fields ("Common Packet Header Fields for Non-Flit Mode")
    logic [2:0]         fmt;
    logic [4:0]         tlp_type;
    logic [2:0]         tc;
    logic               attr2, th, td, ep;
    logic [1:0]         attr, at;
    logic [9:0]         length;
    logic               t9, t8;         // Tag[9:8]
    logic               rsvd_17;        // Reserved (formerly LN)

    // Header DWs 1..3 as raw words (index 0 unused; DW0 comes from the fields)
    logic [31:0]        hdr_dw[4];

    logic [31:0]        payload[$];     // Spec bit numbering, like header DWs
    logic [31:0]        digest;

    // Malformations applied by pack(): size_adjust > 0 appends DWs, < 0
    // removes DWs from the end; truncate_to > 0 cuts the TLP to that many DWs.
    int                 size_adjust = 0;
    int                 truncate_to = 0;

    // Expected parse result, set by directed tests (a second oracle beside
    // the reference model).
    bit                 has_expect;
    tlp_kind_e          exp_kind;
    tlp_err_e           exp_err;
    string              note;

    // Source timing: idle cycles before the first beat; -1 lets the driver pick.
    int                 gap_before = -1;

    // Status, set by the driver
    bit                 done;
    bit                 aborted;

    function new();
        id = next_id++;
        fmt = '0; tlp_type = '0; tc = '0; attr2 = 0; rsvd_17 = 0; th = 0; td = 0; ep = 0;
        attr = '0; at = '0; length = 10'd1; t9 = 0; t8 = 0;
        foreach (hdr_dw[i]) hdr_dw[i] = '0;
        digest = '0;
    endfunction

    //--------------------------------------------------------------------------
    // Field access
    //--------------------------------------------------------------------------
    function logic [31:0] dw0();
        return {fmt, tlp_type, t9, tc, t8, attr2, rsvd_17, th, td, ep, attr, at, length};
    endfunction

    function tlp_kind_e kind();
        return pcie_tlp_decode_kind(fmt, tlp_type);
    endfunction

    function bit be_is_st();
        return pcie_tlp_be_is_st(kind(), th);
    endfunction

    // TLPs with a reserved or prefix Fmt are packed with four header DWs.
    function int unsigned hdr_dws();
        return (fmt[0] || fmt[2]) ? 4 : 3;
    endfunction

    function bit has_data();
        return fmt[1];
    endfunction

    function int unsigned len_dw();
        return (length == '0) ? 1024 : int'(length);
    endfunction

    function void set_len(int unsigned n);
        length = (n >= 1024) ? 10'd0 : 10'(n);
    endfunction

    function void fill_payload(int unsigned n);
        payload.delete();
        repeat (n) payload.push_back($urandom);
    endfunction

    function void set_req(logic [15:0] req_id, logic [7:0] tag, logic [3:0] last_be, logic [3:0] first_be);
        hdr_dw[1] = {req_id, tag, last_be, first_be};
    endfunction

    function logic [3:0] first_be();
        return hdr_dw[1][3:0];
    endfunction

    function logic [3:0] last_be();
        return hdr_dw[1][7:4];
    endfunction

    // Memory/I/O/AtomicOp address. The low two bits hold PH when TH = 1.
    function void set_addr(logic [63:0] a, logic [1:0] ph = 2'b00);
        if (hdr_dws() == 4) begin
            hdr_dw[2] = a[63:32];
            hdr_dw[3] = {a[31:2], ph};
        end else begin
            hdr_dw[2] = {a[31:2], ph};
        end
    endfunction

    function logic [63:0] addr();
        if (hdr_dws() == 4) return {hdr_dw[2], hdr_dw[3][31:2], 2'b00};
        return {32'h0, hdr_dw[2][31:2], 2'b00};
    endfunction

    function void set_fmt_type(logic [2:0] f, logic [4:0] t);
        fmt      = f;
        tlp_type = t;
    endfunction

    //--------------------------------------------------------------------------
    // Building legal TLPs
    //--------------------------------------------------------------------------
    static function logic [3:0] contig_first_be();
        logic [3:0] v[4] = '{4'b1111, 4'b1110, 4'b1100, 4'b1000};
        return v[$urandom_range(0, 3)];
    endfunction

    static function logic [3:0] contig_last_be();
        logic [3:0] v[4] = '{4'b1111, 4'b0111, 4'b0011, 4'b0001};
        return v[$urandom_range(0, 3)];
    endfunction

    static function logic [3:0] nonzero_be();
        return 4'($urandom_range(1, 15));
    endfunction

    // Byte enables satisfying "First/Last DW Byte Enables Rules" for a
    // request of len DW. Where the byte carries ST[7:0] instead, any value
    // is legal, so a random Steering Tag is written.
    function void pick_bes(int unsigned len, bit is_mem);
        logic [3:0] f, l;
        if (be_is_st()) begin
            hdr_dw[1][7:0] = 8'($urandom);
            return;
        end
        if (len == 1) begin
            f = 4'($urandom_range(0, 15));
            l = 4'b0000;
        end else if (len == 2 && is_mem && addr()[2] == 1'b0) begin
            f = nonzero_be();
            l = nonzero_be();
        end else begin
            f = contig_first_be();
            l = contig_last_be();
        end
        hdr_dw[1][7:0] = {l, f};
    endfunction

    // A memory address whose access of len DW stays inside one 4-KB page.
    // 64-bit addresses are kept above 4 GB, as the specification requires
    // of the 4-DW format.
    function logic [63:0] legal_mem_addr(int unsigned len, int unsigned align_bytes = 4);
        logic [63:0] a;
        int unsigned dw_off = $urandom_range(0, 1024 - len);
        a[63:32] = (hdr_dws() == 4) ? 32'($urandom_range(1, 32'hFFFF_FFFF)) : 32'h0;
        a[31:12] = 20'($urandom);
        a[11:0]  = 12'(dw_off * 4);
        a[11:0]  = a[11:0] & ~12'(align_bytes - 1);
        return a;
    endfunction

    // Fills every field for a legal TLP of kind k. len is the payload length
    // for kinds with data, the requested length for MRd/MRdLk, and ignored
    // where the specification fixes it. hdr4 selects the 4-DW format where
    // the kind allows both.
    function void init(tlp_kind_e k, bit hdr4 = 0, int unsigned len = 1);
        logic [15:0] req_id = 16'($urandom);
        logic [7:0]  tag    = 8'($urandom);
        logic [2:0]  status_v[4] = '{3'b000, 3'b001, 3'b010, 3'b100};

        tc = 3'($urandom); attr = 2'($urandom); attr2 = 1'($urandom);
        at = 2'($urandom_range(0, 2)); th = 0; rsvd_17 = 0; ep = 0; td = 0;
        t9 = 1'($urandom); t8 = 1'($urandom);
        payload.delete();
        hdr_dw[1] = $urandom; hdr_dw[2] = $urandom; hdr_dw[3] = $urandom;
        digest = $urandom;

        case (k)
            pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK, pcie_pkg::TLP_MWR, pcie_pkg::TLP_DMWR: begin
                fmt      = {1'b0, k inside {pcie_pkg::TLP_MWR, pcie_pkg::TLP_DMWR}, hdr4};
                tlp_type = (k == pcie_pkg::TLP_MRDLK) ? 5'b00001 :
                           (k == pcie_pkg::TLP_DMWR)  ? 5'b11011 : 5'b00000;
                set_len(len);
                th = ($urandom_range(0, 9) == 0);
                rsvd_17 = ($urandom_range(0, 19) == 0);
                set_addr(legal_mem_addr(len), th ? 2'($urandom) : 2'b00);
                set_req(req_id, tag, 4'b0, 4'b0);
                pick_bes(len, 1'b1);
            end
            pcie_pkg::TLP_IORD, pcie_pkg::TLP_IOWR: begin
                fmt      = (k == pcie_pkg::TLP_IOWR) ? 3'b010 : 3'b000;
                tlp_type = 5'b00010;
                tc = '0; attr = '0; attr2 = 0; at = '0;
                set_len(1);
                set_addr({32'h0, 32'($urandom)});
                set_req(req_id, tag, 4'b0000, nonzero_be());
            end
            pcie_pkg::TLP_CFGRD0, pcie_pkg::TLP_CFGWR0, pcie_pkg::TLP_CFGRD1, pcie_pkg::TLP_CFGWR1: begin
                fmt      = (k == pcie_pkg::TLP_CFGWR0 || k == pcie_pkg::TLP_CFGWR1) ? 3'b010 : 3'b000;
                tlp_type = (k == pcie_pkg::TLP_CFGRD1 || k == pcie_pkg::TLP_CFGWR1) ? 5'b00101 : 5'b00100;
                tc = '0; attr = '0; attr2 = 0; at = '0;
                set_len(1);
                // Bus, Device, Function, Reserved, Extended Register, Register, Reserved
                hdr_dw[2] = {8'($urandom), 5'($urandom), 3'($urandom), 4'h0,
                             4'($urandom), 6'($urandom), 2'b00};
                set_req(req_id, tag, 4'b0000, nonzero_be());
            end
            pcie_pkg::TLP_MSG, pcie_pkg::TLP_MSGD: begin
                fmt      = (k == pcie_pkg::TLP_MSGD) ? 3'b011 : 3'b001;
                tlp_type = {2'b10, 3'($urandom)};
                at       = '0;
                // Length is Reserved for Msg; it must not affect parsing.
                if (k == pcie_pkg::TLP_MSGD) set_len(len);
                else                         length = 10'($urandom);
                hdr_dw[1] = {req_id, tag, 8'($urandom)};    // Message Code in [7:0]
            end
            pcie_pkg::TLP_CPL, pcie_pkg::TLP_CPLD, pcie_pkg::TLP_CPLLK, pcie_pkg::TLP_CPLDLK: begin
                fmt      = (k == pcie_pkg::TLP_CPLD || k == pcie_pkg::TLP_CPLDLK) ? 3'b010 : 3'b000;
                tlp_type = (k == pcie_pkg::TLP_CPLLK || k == pcie_pkg::TLP_CPLDLK) ? 5'b01011 : 5'b01010;
                at       = '0;
                if (fmt[1]) set_len(len);
                else        length = 10'($urandom);
                hdr_dw[1] = {16'($urandom), status_v[$urandom_range(0, 3)], 1'b0, 12'($urandom)};
                hdr_dw[2] = {req_id, tag, 1'b0, 7'($urandom)};
            end
            pcie_pkg::TLP_FETCHADD, pcie_pkg::TLP_SWAP, pcie_pkg::TLP_CAS: begin
                fmt      = {2'b01, hdr4};
                tlp_type = (k == pcie_pkg::TLP_FETCHADD) ? 5'b01100 :
                           (k == pcie_pkg::TLP_SWAP)     ? 5'b01101 : 5'b01110;
                set_len(len);
                set_addr(legal_mem_addr(len, (k == pcie_pkg::TLP_CAS) ? len * 2 : len * 4));
                set_req(req_id, tag, 4'b0000, 4'b0000);
            end
            default: begin
                ip_report::fatal("PCIE_TXN", $sformatf("init(): %s is not a defined kind", k.name()));
            end
        endcase

        if (has_data()) fill_payload(len_dw());
    endfunction

    static function pcie_tlp_txn create(tlp_kind_e k, bit hdr4 = 0, int unsigned len = 1);
        pcie_tlp_txn t = new();
        t.init(k, hdr4, len);
        return t;
    endfunction

    // Lengths a kind may legally carry, capped by cap_dw (payload) or
    // read_cap (read requests).
    static function int unsigned pick_len(tlp_kind_e k, int unsigned cap_dw, int unsigned read_cap,
                                          int unsigned lanes);
        int unsigned r = $urandom_range(0, 99);
        int unsigned short_cap;
        case (k)
            pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK:
                return $urandom_range(1, read_cap);
            pcie_pkg::TLP_FETCHADD, pcie_pkg::TLP_SWAP:
                return $urandom_range(1, 2);
            pcie_pkg::TLP_CAS:
                return 2 << $urandom_range(0, 2);
            pcie_pkg::TLP_MWR, pcie_pkg::TLP_DMWR, pcie_pkg::TLP_MSGD, pcie_pkg::TLP_CPLD,
            pcie_pkg::TLP_CPLDLK: begin
                short_cap = (3 * lanes + 2 < cap_dw) ? 3 * lanes + 2 : cap_dw;
                if (r < 40) return $urandom_range(1, short_cap);
                if (r < 80) return $urandom_range(1, cap_dw);
                if (r < 90) return cap_dw;
                return (cap_dw >= lanes) ? lanes * $urandom_range(1, cap_dw / lanes) : cap_dw;
            end
            default:
                return 1;
        endcase
    endfunction

    // A random legal TLP. mps_dw is the receiver's Max_Payload_Size in DW.
    function void randomize_legal(pcie_tlp_cfg cfg, int unsigned mps_dw);
        tlp_kind_e   k;
        int unsigned cap = (cfg.max_payload_dw < mps_dw) ? cfg.max_payload_dw : mps_dw;
        if (cfg.kinds.size() > 0) k = cfg.kinds[$urandom_range(0, cfg.kinds.size() - 1)];
        else                      k = tlp_kind_e'($urandom_range(0, PCIE_TLP_NUM_KINDS - 3));
        init(k, $urandom_range(0, 99) < cfg.hdr4_pct, pick_len(k, cap, cfg.max_read_dw, cfg.lanes()));
        td = $urandom_range(0, 99) < cfg.td_pct;
        ep = $urandom_range(0, 99) < cfg.ep_pct;
    endfunction

    //--------------------------------------------------------------------------
    // Packing
    //--------------------------------------------------------------------------
    // DWs the TLP occupies when well formed.
    function int unsigned expected_dws();
        return hdr_dws() + (has_data() ? len_dw() : 0) + (td ? 1 : 0);
    endfunction

    function void pack(ref logic [31:0] dws[$]);
        dws.delete();
        dws.push_back(dw0());
        for (int i = 1; i < hdr_dws(); i++) dws.push_back(hdr_dw[i]);
        foreach (payload[i]) dws.push_back(payload[i]);
        if (td) dws.push_back(digest);
        // Extra DWs are a fixed pattern so that pack() is repeatable.
        if (size_adjust > 0) begin
            for (int i = 0; i < size_adjust; i++) dws.push_back({8'hE0, 8'(i), 16'(id)});
        end else begin
            for (int i = 0; i < -size_adjust && dws.size() > 1; i++) void'(dws.pop_back());
        end
        if (truncate_to > 0) begin
            while (dws.size() > truncate_to) void'(dws.pop_back());
        end
    endfunction

    function string convert2string();
        string s;
        s = $sformatf("#%0d %s fmt=%b type=%b len=%0d td=%0b ep=%0b payload=%0d",
                      id, pcie_tlp_kind_name(kind()), fmt, tlp_type, len_dw(), td, ep, payload.size());
        if (size_adjust != 0) s = {s, $sformatf(" size_adjust=%0d", size_adjust)};
        if (truncate_to > 0)  s = {s, $sformatf(" truncate_to=%0d", truncate_to)};
        if (note != "")       s = {s, " (", note, ")"};
        return s;
    endfunction

endclass
