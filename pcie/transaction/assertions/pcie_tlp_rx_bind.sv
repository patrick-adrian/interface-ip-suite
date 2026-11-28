//==============================================================================
//  File:         pcie_tlp_rx_bind.sv
//  Description:  Attaches the TLP stream checkers (input and output ports)
//                and the block assertions to every pcie_tlp_rx instance.
//==============================================================================

bind pcie_tlp_rx pcie_tlp_stream_checker #(
    .DATA_W      (DATA_W),
    .USER_W      (1),
    .ALLOW_EMPTY (1'b0),
    .NAME        ("pcie_tlp_rx.s_tlp")
) u_s_tlp_checker (
    .clk    (clk_i),
    .rst_n  (rst_ni),
    .tvalid (s_tlp_tvalid),
    .tready (s_tlp_tready),
    .tdata  (s_tlp_tdata),
    .tkeep  (s_tlp_tkeep),
    .tlast  (s_tlp_tlast),
    .user   (1'b0)
);

bind pcie_tlp_rx pcie_tlp_stream_checker #(
    .DATA_W      (DATA_W),
    .USER_W      (128 + 5 + 4),
    .ALLOW_EMPTY (1'b1),
    .NAME        ("pcie_tlp_rx.m_tlp")
) u_m_tlp_checker (
    .clk    (clk_i),
    .rst_n  (rst_ni),
    .tvalid (m_tlp_tvalid),
    .tready (m_tlp_tready),
    .tdata  (m_tlp_tdata),
    .tkeep  (m_tlp_tkeep),
    .tlast  (m_tlp_tlast),
    .user   ({m_tlp_hdr, m_tlp_kind, m_tlp_err})
);

bind pcie_tlp_rx pcie_tlp_rx_sva #(
    .DATA_W (DATA_W)
) u_pcie_tlp_rx_sva (
    .clk        (clk_i),
    .rst_n      (rst_ni),
    .s_tready   (s_tlp_tready),
    .m_tvalid   (m_tlp_tvalid),
    .m_tready   (m_tlp_tready),
    .m_tkeep    (m_tlp_tkeep),
    .m_tlast    (m_tlp_tlast),
    .m_hdr      (m_tlp_hdr),
    .m_kind     (m_tlp_kind),
    .m_err      (m_tlp_err),
    .fifo_cnt   (fifo_cnt_q),
    .flush      (flush_q),
    .hold_valid (hold_valid_q),
    .push_flush (push_flush),
    .push_hold  (push_hold),
    .push_empty (push_empty)
);
