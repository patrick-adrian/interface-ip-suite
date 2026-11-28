//==============================================================================
//  File:         axil_regbank_bind.sv
//  Description:  Attaches the AXI4-Lite protocol checker and the block
//                assertions to every axil_regbank instance.
//==============================================================================

bind axil_regbank axil_protocol_checker #(
    .ADDR_W (ADDR_W),
    .DATA_W (DATA_W),
    .NAME   ("axil_regbank.s_axil")
) u_axil_protocol_checker (
    .clk     (clk_i),
    .rst_n   (rst_ni),
    .awvalid (s_axil_awvalid),
    .awready (s_axil_awready),
    .awaddr  (s_axil_awaddr),
    .awprot  (s_axil_awprot),
    .wvalid  (s_axil_wvalid),
    .wready  (s_axil_wready),
    .wdata   (s_axil_wdata),
    .wstrb   (s_axil_wstrb),
    .bvalid  (s_axil_bvalid),
    .bready  (s_axil_bready),
    .bresp   (s_axil_bresp),
    .arvalid (s_axil_arvalid),
    .arready (s_axil_arready),
    .araddr  (s_axil_araddr),
    .arprot  (s_axil_arprot),
    .rvalid  (s_axil_rvalid),
    .rready  (s_axil_rready),
    .rdata   (s_axil_rdata),
    .rresp   (s_axil_rresp)
);

bind axil_regbank axil_regbank_sva #(
    .DATA_W     (DATA_W),
    .NUM_REGS   (NUM_REGS),
    .WRITE_MASK (WRITE_MASK)
) u_axil_regbank_sva (
    .clk     (clk_i),
    .rst_n   (rst_ni),
    .bvalid  (s_axil_bvalid),
    .bresp   (s_axil_bresp),
    .rvalid  (s_axil_rvalid),
    .rresp   (s_axil_rresp),
    .reg_q   (reg_q_o),
    .reg_hw  (reg_hw_i),
    .reg_wr  (reg_wr_o),
    .reg_rd  (reg_rd_o),
    .wr_fire (wr_fire),
    .rd_fire (rd_fire),
    .wr_hit  (wr_hit),
    .rd_hit  (rd_hit),
    .aw_held (aw_held_q),
    .w_held  (w_held_q),
    .bready  (s_axil_bready)
);
