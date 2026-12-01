//==============================================================================
//  Module:       pcie_tlp_rx
//  File:         pcie_tlp_rx.sv
//  Description:  Receive-side TLP parser. Takes TLPs as a byte stream from a
//                data-link layer or a PCIe hard IP, decodes Fmt/Type, checks
//                the Malformed TLP rules listed in ../docs/pcie_tlp_rx.md,
//                strips the header and TLP Digest, and forwards the payload
//                realigned to lane 0 with the header as sideband.
//
//  Stream format (both sides): DATA_W/32 DW lanes; byte k of a beat is
//  tdata[8k +: 8], so bytes appear in link transmission order. tkeep has one
//  bit per DW, is contiguous from lane 0, and is all ones except on the
//  last beat. One input TLP (tlast-delimited) gives one output TLP of at
//  least one beat; a TLP without payload is a single beat with tkeep = 0.
//
//  Cut-through: the error code is final on the last output beat, which is
//  emitted only after the input TLP has ended.
//
//  Throughput:   One input beat per cycle. Some TLPs need one extra output
//                cycle after their last input beat (datasheet, "Timing").
//  Latency:      An output beat is valid the cycle after the input beat that
//                completes it.
//==============================================================================

module pcie_tlp_rx #(
    parameter int unsigned DATA_W         = 64,
    // Enable the checks the specification lists as optional for receivers.
    parameter bit          CHECK_OPTIONAL = 1'b1
) (
    input  logic                    clk_i,
    input  logic                    rst_ni,

    // Device Control register, Max_Payload_Size encoding. Change only while
    // no TLP is in progress.
    input  logic [2:0]              cfg_max_payload_i,

    // TLP stream from the link side
    input  logic                    s_tlp_tvalid,
    output logic                    s_tlp_tready,
    input  logic [DATA_W-1:0]       s_tlp_tdata,
    input  logic [DATA_W/32-1:0]    s_tlp_tkeep,
    input  logic                    s_tlp_tlast,

    // Parsed TLP: payload stream plus header sideband, constant for every
    // beat of a TLP
    output logic                    m_tlp_tvalid,
    input  logic                    m_tlp_tready,
    output logic [DATA_W-1:0]       m_tlp_tdata,
    output logic [DATA_W/32-1:0]    m_tlp_tkeep,
    output logic                    m_tlp_tlast,
    output logic [127:0]            m_tlp_hdr,      // DW i at [32i +: 32], spec bit numbering
    output pcie_pkg::tlp_kind_e     m_tlp_kind,
    output pcie_pkg::tlp_err_e      m_tlp_err       // Final on the last beat
);

    //--------------------------------------------------------------------------
    // Derived parameters and elaboration-time checks
    //--------------------------------------------------------------------------
    localparam int unsigned N      = DATA_W / 32;      // DW lanes per beat
    localparam int unsigned CNT_W  = $clog2(N + 1);
    localparam int unsigned BEAT_W = 12;               // Saturates; ample for 1029-DW TLPs

    // Payload position for each header size: start lane (S) and beat (B).
    localparam int unsigned S3 = 3 % N;
    localparam int unsigned S4 = 4 % N;
    localparam int unsigned B3 = 3 / N;
    localparam int unsigned B4 = 4 / N;

    if (DATA_W != 64 && DATA_W != 128 && DATA_W != 256) begin : g_bad_data_w
        $fatal(1, "pcie_tlp_rx: DATA_W must be 64, 128, or 256 (got %0d)", DATA_W);
    end

    typedef logic [31:0] dw_t;

    function automatic dw_t bswap(input dw_t d);
        return {d[7:0], d[15:8], d[23:16], d[31:24]};
    endfunction

    function automatic pcie_pkg::tlp_kind_e decode_kind(input logic [2:0] fmt,
                                                        input logic [4:0] tlp_type);
        pcie_pkg::tlp_kind_e k;
        k = pcie_pkg::TLP_UNDEF;
        case (fmt)
            pcie_pkg::FMT_3DW_NO_DATA: begin
                case (tlp_type)
                    pcie_pkg::TYPE_MEM:    k = pcie_pkg::TLP_MRD;
                    pcie_pkg::TYPE_MEM_LK: k = pcie_pkg::TLP_MRDLK;
                    pcie_pkg::TYPE_IO:     k = pcie_pkg::TLP_IORD;
                    pcie_pkg::TYPE_CFG0:   k = pcie_pkg::TLP_CFGRD0;
                    pcie_pkg::TYPE_CFG1:   k = pcie_pkg::TLP_CFGRD1;
                    pcie_pkg::TYPE_CPL:    k = pcie_pkg::TLP_CPL;
                    pcie_pkg::TYPE_CPL_LK: k = pcie_pkg::TLP_CPLLK;
                    default:               k = pcie_pkg::TLP_UNDEF;
                endcase
            end
            pcie_pkg::FMT_4DW_NO_DATA: begin
                if (tlp_type == pcie_pkg::TYPE_MEM)                 k = pcie_pkg::TLP_MRD;
                else if (tlp_type == pcie_pkg::TYPE_MEM_LK)         k = pcie_pkg::TLP_MRDLK;
                else if (tlp_type[4:3] == pcie_pkg::TYPE_MSG_HI)    k = pcie_pkg::TLP_MSG;
            end
            pcie_pkg::FMT_3DW_DATA: begin
                case (tlp_type)
                    pcie_pkg::TYPE_MEM:      k = pcie_pkg::TLP_MWR;
                    pcie_pkg::TYPE_IO:       k = pcie_pkg::TLP_IOWR;
                    pcie_pkg::TYPE_CFG0:     k = pcie_pkg::TLP_CFGWR0;
                    pcie_pkg::TYPE_CFG1:     k = pcie_pkg::TLP_CFGWR1;
                    pcie_pkg::TYPE_CPL:      k = pcie_pkg::TLP_CPLD;
                    pcie_pkg::TYPE_CPL_LK:   k = pcie_pkg::TLP_CPLDLK;
                    pcie_pkg::TYPE_FETCHADD: k = pcie_pkg::TLP_FETCHADD;
                    pcie_pkg::TYPE_SWAP:     k = pcie_pkg::TLP_SWAP;
                    pcie_pkg::TYPE_CAS:      k = pcie_pkg::TLP_CAS;
                    pcie_pkg::TYPE_DMWR:     k = pcie_pkg::TLP_DMWR;
                    default:                 k = pcie_pkg::TLP_UNDEF;
                endcase
            end
            pcie_pkg::FMT_4DW_DATA: begin
                case (tlp_type)
                    pcie_pkg::TYPE_MEM:      k = pcie_pkg::TLP_MWR;
                    pcie_pkg::TYPE_FETCHADD: k = pcie_pkg::TLP_FETCHADD;
                    pcie_pkg::TYPE_SWAP:     k = pcie_pkg::TLP_SWAP;
                    pcie_pkg::TYPE_CAS:      k = pcie_pkg::TLP_CAS;
                    pcie_pkg::TYPE_DMWR:     k = pcie_pkg::TLP_DMWR;
                    default: begin
                        if (tlp_type[4:3] == pcie_pkg::TYPE_MSG_HI) k = pcie_pkg::TLP_MSGD;
                    end
                endcase
            end
            pcie_pkg::FMT_PREFIX: k = pcie_pkg::TLP_PREFIX;
            default:              k = pcie_pkg::TLP_UNDEF;
        endcase
        return k;
    endfunction

    //--------------------------------------------------------------------------
    // Output FIFO entry and storage (two entries, registered outputs)
    //--------------------------------------------------------------------------
    typedef struct packed {
        logic [N-1:0][31:0]  data;
        logic [N-1:0]        keep;
        logic                last;
        logic [3:0][31:0]    hdr;
        pcie_pkg::tlp_kind_e kind;
        pcie_pkg::tlp_err_e  err;
    } entry_t;

    entry_t     fifo_q [2];
    logic [1:0] fifo_cnt_q;
    logic       wptr_q, rptr_q;
    logic       push, pop;
    entry_t     push_entry;

    //--------------------------------------------------------------------------
    // Input beat
    //--------------------------------------------------------------------------
    logic                flush_q;
    logic                in_fire;
    logic [N-1:0][31:0]  in_dw;
    logic [CNT_W-1:0]    kcnt;

    assign s_tlp_tready = (fifo_cnt_q != 2'd2) && !flush_q;
    assign in_fire      = s_tlp_tvalid && s_tlp_tready;
    assign in_dw        = s_tlp_tdata;
    assign kcnt         = CNT_W'($countones(s_tlp_tkeep));

    //--------------------------------------------------------------------------
    // Header capture. hdr_now merges the stored header with header DWs in
    // the current beat; at beat 0, DWs not yet received read as 0.
    //--------------------------------------------------------------------------
    logic [BEAT_W-1:0]   beat_q;
    logic [3:0][31:0]    hdr_q, hdr_now;

    for (genvar h = 0; h < 4; h++) begin : g_hdr
        localparam int unsigned HB = h / N;
        localparam int unsigned HL = h % N;
        always_comb begin
            if (in_fire && beat_q == BEAT_W'(HB) && HL < 32'(kcnt)) begin
                hdr_now[h] = bswap(in_dw[HL]);
            end else if (in_fire && beat_q == '0) begin
                hdr_now[h] = '0;
            end else begin
                hdr_now[h] = hdr_q[h];
            end
        end
    end

    //--------------------------------------------------------------------------
    // Header decode
    //--------------------------------------------------------------------------
    // Only the fields the checks need are read; the full header is forwarded
    // on m_tlp_hdr, and address bits outside [11:2] do not affect the checks.
    /* verilator lint_off UNUSEDSIGNAL */
    pcie_pkg::tlp_dw0_t     dw0;
    pcie_pkg::tlp_req_dw1_t dw1;
    logic [31:0]            addr_lo;
    /* verilator lint_on UNUSEDSIGNAL */
    pcie_pkg::tlp_kind_e    kind;
    logic                   hdr4, fmt_ok, has_data;
    logic [10:0]            len_dw, lp;
    logic [11:0]            exp_total;
    logic [3:0][31:0]       hdr_out;
    logic [CNT_W-1:0]       s_lane;     // Payload start lane, 0..N-1
    logic [1:0]             b_beat;     // Payload start beat, 0..2

    assign dw0      = pcie_pkg::tlp_dw0_t'(hdr_now[0]);
    assign dw1      = pcie_pkg::tlp_req_dw1_t'(hdr_now[1]);
    assign kind     = decode_kind(dw0.fmt, dw0.tlp_type);
    assign hdr4     = dw0.fmt[0];
    assign fmt_ok   = (kind != pcie_pkg::TLP_PREFIX) && (kind != pcie_pkg::TLP_UNDEF);
    assign has_data = dw0.fmt[1];
    assign len_dw   = (dw0.length == '0) ? 11'd1024 : {1'b0, dw0.length};
    assign lp       = (fmt_ok && has_data) ? len_dw : 11'd0;
    assign exp_total = (hdr4 ? 12'd4 : 12'd3) + {1'b0, lp} + {11'd0, dw0.td};
    assign addr_lo  = hdr4 ? hdr_now[3] : hdr_now[2];
    assign s_lane   = hdr4 ? CNT_W'(S4) : CNT_W'(S3);
    assign b_beat   = hdr4 ? 2'(B4) : 2'(B3);

    // DW3 of a 3-DW header is payload, not header: report it as 0.
    always_comb begin
        hdr_out = hdr_now;
        if (!dw0.fmt[2] && !dw0.fmt[0]) hdr_out[3] = '0;
    end

    //--------------------------------------------------------------------------
    // Error detection. err_hdr uses header fields only; err_fin adds the
    // checks that need the TLP size and is valid on the last input beat.
    //--------------------------------------------------------------------------
    logic [15:0]          total_dw;
    logic [2:0]           mps_enc;
    logic [10:0]          mps_dw;
    logic                 is_mem, is_iocfg, be_is_st, first_contig, last_contig;
    logic                 mps_err, io_cfg_err, be_err, kb_err;
    pcie_pkg::tlp_err_e   err_hdr, err_fin;

    assign total_dw = (16'(beat_q) * 16'(N)) + 16'(kcnt);
    assign mps_enc  = (cfg_max_payload_i > 3'd5) ? 3'd5 : cfg_max_payload_i;
    assign mps_dw   = 11'd32 << mps_enc;

    assign is_mem   = kind inside {pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK, pcie_pkg::TLP_MWR,
                                   pcie_pkg::TLP_DMWR};
    assign is_iocfg = kind inside {pcie_pkg::TLP_IORD, pcie_pkg::TLP_IOWR,
                                   pcie_pkg::TLP_CFGRD0, pcie_pkg::TLP_CFGWR0,
                                   pcie_pkg::TLP_CFGRD1, pcie_pkg::TLP_CFGWR1};
    // Memory Read and DMWr Requests with TH set carry ST[7:0] where the byte
    // enables would be, so there are no byte enables to check.
    assign be_is_st = dw0.th && (kind inside {pcie_pkg::TLP_MRD, pcie_pkg::TLP_MRDLK,
                                              pcie_pkg::TLP_DMWR});

    assign first_contig = dw1.first_be inside {4'b1111, 4'b1110, 4'b1100, 4'b1000};
    assign last_contig  = dw1.last_be  inside {4'b1111, 4'b0111, 4'b0011, 4'b0001};

    // AT is not checked on I/O and Configuration Requests: the specification
    // says receivers are not required or encouraged to.
    assign mps_err    = fmt_ok && has_data && (len_dw > mps_dw);
    assign io_cfg_err = is_iocfg && (dw0.tc != '0 || dw0.attr != '0 ||
                                     dw0.length != 10'd1 || dw1.last_be != '0);
    always_comb begin
        be_err = 1'b0;
        if ((is_mem && !be_is_st) || is_iocfg) begin
            if (len_dw == 11'd1) begin
                be_err = (dw1.last_be != '0);
            end else if (dw1.first_be == '0 || dw1.last_be == '0) begin
                be_err = 1'b1;
            end else if (!(is_mem && len_dw == 11'd2 && !addr_lo[2])) begin
                be_err = !first_contig || !last_contig;
            end
        end
    end
    assign kb_err = is_mem && ((12'(addr_lo[11:2]) + 12'(len_dw)) > 12'd1024);

    // Priority order is the numeric order of tlp_err_e.
    logic truncated, length_err;
    pcie_pkg::tlp_err_e err_opt;

    assign truncated  = total_dw < (hdr4 ? 16'd4 : 16'd3);
    assign length_err = total_dw != 16'(exp_total);

    always_comb begin
        if (CHECK_OPTIONAL && io_cfg_err)      err_opt = pcie_pkg::TLP_ERR_IO_CFG;
        else if (CHECK_OPTIONAL && be_err)     err_opt = pcie_pkg::TLP_ERR_BYTE_EN;
        else if (CHECK_OPTIONAL && kb_err)     err_opt = pcie_pkg::TLP_ERR_4KB;
        else                                   err_opt = pcie_pkg::TLP_ERR_NONE;

        if (kind == pcie_pkg::TLP_PREFIX)      err_hdr = pcie_pkg::TLP_ERR_PREFIX;
        else if (kind == pcie_pkg::TLP_UNDEF)  err_hdr = pcie_pkg::TLP_ERR_FMT_TYPE;
        else if (mps_err)                      err_hdr = pcie_pkg::TLP_ERR_MPS;
        else                                   err_hdr = err_opt;

        if (kind == pcie_pkg::TLP_PREFIX)      err_fin = pcie_pkg::TLP_ERR_PREFIX;
        else if (kind == pcie_pkg::TLP_UNDEF)  err_fin = pcie_pkg::TLP_ERR_FMT_TYPE;
        else if (truncated)                    err_fin = pcie_pkg::TLP_ERR_TRUNCATED;
        else if (mps_err)                      err_fin = pcie_pkg::TLP_ERR_MPS;
        else if (length_err)                   err_fin = pcie_pkg::TLP_ERR_LENGTH;
        else                                   err_fin = err_opt;
    end

    //--------------------------------------------------------------------------
    // Payload realignment
    //
    // Output beat j holds TLP DWs H + jN .. H + jN + N-1. With S = H mod N,
    // those are lanes S..N-1 of one input beat and lanes 0..S-1 of the next,
    // so a beat is formed from the previous and current input beats. When
    // S = 0 it is the current beat alone. A formed beat that holds the last
    // payload DW waits in the hold register until the input TLP ends (its
    // error code depends on the TLP size). If the last input beat has payload
    // beyond lane S-1, those DWs form one more beat in a flush cycle.
    //--------------------------------------------------------------------------
    logic [N-1:0][31:0]  prev_q;
    logic [10:0]         rem_q, rem_now, rem_after;
    logic                hold_valid_q;
    logic [N-1:0][31:0]  hold_data_q;
    logic [N-1:0]        hold_keep_q;
    logic [CNT_W-1:0]    flush_cnt_q;
    pcie_pkg::tlp_err_e  err_fin_q;

    logic [2*N-1:0][31:0] cat;
    logic [CNT_W-1:0]     off_sel;      // First lane of cat used: S, or N when S = 0
    logic                 form_ok, form, formed_last, to_hold, flush_next;
    logic [CNT_W-1:0]     avail, form_cnt, beat_cnt, flush_cnt;
    logic [N-1:0][31:0]   beat_data;
    logic [N-1:0]         beat_keep;

    assign rem_now = (in_fire && beat_q == '0) ? lp : rem_q;
    assign cat     = {in_dw, prev_q};

    // With DATA_W = 256 the payload always starts in beat 0, so the
    // comparisons against b_beat are constant for that width.
    logic past_b_beat;
    /* verilator lint_off UNSIGNED */
    assign past_b_beat = (beat_q >= BEAT_W'(b_beat));
    /* verilator lint_on UNSIGNED */

    always_comb begin
        if (s_lane == '0) begin
            form_ok = past_b_beat;
            avail   = kcnt;
        end else begin
            form_ok = past_b_beat && (beat_q != BEAT_W'(b_beat));
            avail   = CNT_W'(N) - s_lane + ((kcnt < s_lane) ? kcnt : s_lane);
        end
    end

    assign form      = in_fire && form_ok && (rem_now != '0);
    assign form_cnt  = (rem_now < 11'(avail)) ? CNT_W'(rem_now) : avail;
    assign rem_after = rem_now - (form ? 11'(form_cnt) : 11'd0);

    assign flush_next = in_fire && s_tlp_tlast && (s_lane != '0) && past_b_beat &&
                        (rem_after != '0) && (kcnt > s_lane);
    assign flush_cnt  = (rem_after < 11'(kcnt - s_lane)) ? CNT_W'(rem_after) : CNT_W'(kcnt - s_lane);

    assign formed_last = s_tlp_tlast && !flush_next;
    assign to_hold     = form && (rem_after == '0) && !s_tlp_tlast;

    // One beat former serves both the normal and the flush cycle: in a flush
    // cycle prev_q holds the last input beat and only lanes below
    // flush_cnt_q (all from prev_q) are kept.
    assign off_sel  = (s_lane == '0) ? CNT_W'(N) : s_lane;
    assign beat_cnt = flush_q ? flush_cnt_q : form_cnt;

    always_comb begin
        for (int i = 0; i < N; i++) begin
            beat_keep[i] = (i < 32'(beat_cnt));
            beat_data[i] = beat_keep[i] ? cat[i + 32'(off_sel)] : '0;
        end
    end

    //--------------------------------------------------------------------------
    // FIFO write: at most one beat per cycle
    //--------------------------------------------------------------------------
    logic push_formed, push_hold, push_empty, push_flush;

    assign push_flush  = flush_q && (fifo_cnt_q != 2'd2);
    assign push_formed = form && !to_hold;
    assign push_hold   = in_fire && s_tlp_tlast && hold_valid_q;
    assign push_empty  = in_fire && s_tlp_tlast && !form && !hold_valid_q && !flush_next;
    assign push        = push_flush || push_formed || push_hold || push_empty;

    always_comb begin
        push_entry.hdr  = hdr_out;
        push_entry.kind = kind;
        push_entry.last = 1'b1;
        push_entry.err  = err_fin;
        push_entry.data = beat_data;
        push_entry.keep = beat_keep;
        if (push_flush) begin
            push_entry.err  = err_fin_q;
        end else if (push_formed) begin
            push_entry.last = formed_last;
            push_entry.err  = formed_last ? err_fin : err_hdr;
        end else if (push_hold) begin
            push_entry.data = hold_data_q;
            push_entry.keep = hold_keep_q;
        end else begin
            push_entry.data = '0;
            push_entry.keep = '0;
        end
    end

    //--------------------------------------------------------------------------
    // Sequential state
    //--------------------------------------------------------------------------
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            beat_q       <= '0;
            flush_q      <= 1'b0;
            hold_valid_q <= 1'b0;
        end else begin
            if (in_fire) begin
                if (s_tlp_tlast)          beat_q <= '0;
                else if (beat_q != '1)    beat_q <= beat_q + 1'b1;
            end
            if (in_fire) begin
                flush_q <= flush_next;
            end else if (push_flush) begin
                flush_q <= 1'b0;
            end
            if (to_hold) begin
                hold_valid_q <= 1'b1;
            end else if (in_fire && s_tlp_tlast) begin
                hold_valid_q <= 1'b0;
            end
        end
    end

    // Qualified by beat_q, flush_q, and hold_valid_q: no reset needed.
    always_ff @(posedge clk_i) begin
        if (in_fire) begin
            hdr_q       <= hdr_now;
            prev_q      <= in_dw;
            rem_q       <= rem_after;
            flush_cnt_q <= flush_cnt;
            err_fin_q   <= err_fin;
        end
        if (to_hold) begin
            hold_data_q <= beat_data;
            hold_keep_q <= beat_keep;
        end
    end

    //--------------------------------------------------------------------------
    // Output FIFO
    //--------------------------------------------------------------------------
    assign pop = m_tlp_tvalid && m_tlp_tready;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            fifo_cnt_q <= '0;
            wptr_q     <= 1'b0;
            rptr_q     <= 1'b0;
        end else begin
            if (push) wptr_q <= ~wptr_q;
            if (pop)  rptr_q <= ~rptr_q;
            fifo_cnt_q <= fifo_cnt_q + {1'b0, push} - {1'b0, pop};
        end
    end

    always_ff @(posedge clk_i) begin
        if (push) fifo_q[wptr_q] <= push_entry;
    end

    entry_t head;
    assign head = fifo_q[rptr_q];

    assign m_tlp_tvalid = (fifo_cnt_q != '0);
    assign m_tlp_tdata  = head.data;
    assign m_tlp_tkeep  = head.keep;
    assign m_tlp_tlast  = head.last;
    assign m_tlp_hdr    = head.hdr;
    assign m_tlp_kind   = head.kind;
    assign m_tlp_err    = head.err;

endmodule
