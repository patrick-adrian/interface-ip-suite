//==============================================================================
//  Module:       pcie_tlp_rx_sva
//  File:         pcie_tlp_rx_sva.sv
//  Description:  Block-specific assertions for pcie_tlp_rx (the stream
//                format rules are in pcie_tlp_stream_checker). Bound to the
//                RTL by pcie_tlp_rx_bind.sv; simulation and formal only.
//
//  Rules checked:
//    B1  m_tlp_tvalid is low whenever reset is asserted.
//    B2  The header sideband (hdr, kind) is constant across a TLP's beats.
//    B3  A TLP never carries more payload DWs than its header announces.
//    B4  A TLP whose last beat reports no error carries exactly the
//        announced payload.
//    B5  A TLP Prefix or undefined Fmt/Type gives a single empty beat with
//        the matching error code.
//    B6  DW3 of the header sideband is 0 when Fmt gives a 3-DW header.
//    B7  s_tlp_tready is low exactly when the output buffer is full or a
//        flush cycle is pending.
//==============================================================================

module pcie_tlp_rx_sva #(
    parameter int unsigned DATA_W = 64
) (
    input logic                  clk,
    input logic                  rst_n,
    input logic                  s_tready,
    input logic                  m_tvalid,
    input logic                  m_tready,
    input logic [DATA_W/32-1:0]  m_tkeep,
    input logic                  m_tlast,
    input logic [127:0]          m_hdr,
    input logic [4:0]            m_kind,
    input logic [3:0]            m_err,
    // Internal state
    input logic [1:0]            fifo_cnt,
    input logic                  flush,
    input logic                  hold_valid,
    input logic                  push_flush,
    input logic                  push_hold,
    input logic                  push_empty
);

    localparam logic [4:0] KIND_PREFIX = 5'(pcie_pkg::TLP_PREFIX);
    localparam logic [4:0] KIND_UNDEF  = 5'(pcie_pkg::TLP_UNDEF);
    localparam logic [3:0] ERR_NONE    = 4'(pcie_pkg::TLP_ERR_NONE);

    logic         hs;
    logic         in_tlp_q;
    logic [127:0] hdr_q;
    logic [4:0]   kind_q;
    logic [10:0]  cnt_q, cnt_now, lp;
    logic [2:0]   fmt;

    assign hs      = m_tvalid && m_tready;
    assign fmt     = m_hdr[31:29];
    assign lp      = (m_kind == KIND_PREFIX || m_kind == KIND_UNDEF || !fmt[1]) ? 11'd0 :
                     (m_hdr[9:0] == '0) ? 11'd1024 : {1'b0, m_hdr[9:0]};
    assign cnt_now = cnt_q + 11'($countones(m_tkeep));

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            in_tlp_q <= 1'b0;
            cnt_q    <= '0;
            hdr_q    <= '0;
            kind_q   <= '0;
        end else if (hs) begin
            in_tlp_q <= !m_tlast;
            cnt_q    <= m_tlast ? '0 : cnt_now;
            hdr_q    <= m_hdr;
            kind_q   <= m_kind;
        end
    end

    a_no_valid_in_reset: assert property (@(posedge clk) !rst_n |-> !m_tvalid)
        else $error("[pcie_tlp_rx] B1: m_tlp_tvalid high during reset");

    a_sideband_constant: assert property (@(posedge clk) disable iff (!rst_n)
        (m_tvalid && in_tlp_q) |-> (m_hdr == hdr_q && m_kind == kind_q)
    ) else $error("[pcie_tlp_rx] B2: header sideband changed within a TLP");

    a_payload_bounded: assert property (@(posedge clk) disable iff (!rst_n)
        m_tvalid |-> (cnt_now <= lp)
    ) else $error("[pcie_tlp_rx] B3: %0d payload DWs, header announces %0d", cnt_now, lp);

    a_payload_exact_if_ok: assert property (@(posedge clk) disable iff (!rst_n)
        (m_tvalid && m_tlast && m_err == ERR_NONE) |-> (cnt_now == lp)
    ) else $error("[pcie_tlp_rx] B4: error-free TLP with %0d payload DWs, header announces %0d", cnt_now, lp);

    a_prefix_beat: assert property (@(posedge clk) disable iff (!rst_n)
        (m_tvalid && m_kind == KIND_PREFIX) |->
            (!in_tlp_q && m_tlast && m_tkeep == '0 && m_err == 4'(pcie_pkg::TLP_ERR_PREFIX))
    ) else $error("[pcie_tlp_rx] B5: TLP Prefix not reported as one empty beat with ERR_PREFIX");

    a_undef_beat: assert property (@(posedge clk) disable iff (!rst_n)
        (m_tvalid && m_kind == KIND_UNDEF) |->
            (!in_tlp_q && m_tlast && m_tkeep == '0 && m_err == 4'(pcie_pkg::TLP_ERR_FMT_TYPE))
    ) else $error("[pcie_tlp_rx] B5: undefined Fmt/Type not reported as one empty beat with ERR_FMT_TYPE");

    a_dw3_zero_3dw: assert property (@(posedge clk) disable iff (!rst_n)
        (m_tvalid && !fmt[2] && !fmt[0]) |-> (m_hdr[127:96] == '0)
    ) else $error("[pcie_tlp_rx] B6: header DW3 non-zero for a 3-DW header");

    a_tready_rule: assert property (@(posedge clk) disable iff (!rst_n)
        s_tready == !(fifo_cnt == 2'd2 || flush)
    ) else $error("[pcie_tlp_rx] B7: s_tlp_tready does not follow buffer/flush state");

    c_flush:            cover property (@(posedge clk) disable iff (!rst_n) push_flush);
    c_flush_waits:      cover property (@(posedge clk) disable iff (!rst_n) flush && fifo_cnt == 2'd2);
    c_hold_used:        cover property (@(posedge clk) disable iff (!rst_n) push_hold);
    c_hold_waits:       cover property (@(posedge clk) disable iff (!rst_n) hold_valid && !push_hold);
    c_empty_beat:       cover property (@(posedge clk) disable iff (!rst_n) push_empty);
    c_buffer_full:      cover property (@(posedge clk) disable iff (!rst_n) fifo_cnt == 2'd2);
    c_err_after_data:   cover property (@(posedge clk) disable iff (!rst_n)
                                        hs && m_tlast && m_err != ERR_NONE && cnt_q != '0);
    c_out_back_to_back: cover property (@(posedge clk) disable iff (!rst_n)
                                        hs && !in_tlp_q && $past(hs && m_tlast));

endmodule
