//==============================================================================
//  Module:       axil_protocol_checker
//  File:         axil_protocol_checker.sv
//  Description:  Passive AXI4-Lite protocol checker. Bind it to any AXI4-Lite
//                manager or subordinate port. Simulation and formal only.
//
//  Reference:    AMBA AXI Protocol Specification, ARM IHI 0022 (Issue H.c):
//                "Clock and reset", "Basic read and write transactions",
//                "Relationships between the channels", and the AXI4-Lite
//                chapter. See docs/protocol_references.md.
//
//  Rules checked:
//    R1  VALID signals are LOW while ARESETn is asserted.
//    R2  VALID is not asserted at the first rising edge after reset release.
//    R3  Per channel: VALID held until handshake, payload stable while
//        stalled, no X/Z (vr_handshake_sva).
//    R4  BVALID only after both the AW and W handshakes of that write.
//    R5  RVALID only after the AR handshake of that read.
//    R6  EXOKAY is never returned (not supported by AXI4-Lite).
//==============================================================================

module axil_protocol_checker #(
    parameter int unsigned ADDR_W = 32,
    parameter int unsigned DATA_W = 32,
    parameter string       NAME   = "axil"
) (
    input logic                 clk,
    input logic                 rst_n,

    input logic                 awvalid,
    input logic                 awready,
    input logic [ADDR_W-1:0]    awaddr,
    input logic [2:0]           awprot,

    input logic                 wvalid,
    input logic                 wready,
    input logic [DATA_W-1:0]    wdata,
    input logic [DATA_W/8-1:0]  wstrb,

    input logic                 bvalid,
    input logic                 bready,
    input logic [1:0]           bresp,

    input logic                 arvalid,
    input logic                 arready,
    input logic [ADDR_W-1:0]    araddr,
    input logic [2:0]           arprot,

    input logic                 rvalid,
    input logic                 rready,
    input logic [DATA_W-1:0]    rdata,
    input logic [1:0]           rresp
);

    localparam logic [1:0] RESP_EXOKAY = 2'b01;

    //--------------------------------------------------------------------------
    // R1, R2: reset
    //--------------------------------------------------------------------------
    a_reset_valids_low: assert property (
        @(posedge clk) !rst_n |-> !(awvalid || wvalid || arvalid || bvalid || rvalid)
    ) else $error("[%s] R1: VALID asserted during reset", NAME);

    a_no_valid_at_reset_exit: assert property (
        @(posedge clk) $rose(rst_n) |-> !(awvalid || wvalid || arvalid || bvalid || rvalid)
    ) else $error("[%s] R2: VALID asserted at the first edge after reset release", NAME);

    //--------------------------------------------------------------------------
    // R3: per-channel handshake rules
    //--------------------------------------------------------------------------
    vr_handshake_sva #(.NAME({NAME, ".AW"}), .PAYLOAD_W(ADDR_W + 3)) u_aw (
        .clk, .rst_n, .valid(awvalid), .ready(awready), .payload({awaddr, awprot}));

    vr_handshake_sva #(.NAME({NAME, ".W"}), .PAYLOAD_W(DATA_W + DATA_W/8)) u_w (
        .clk, .rst_n, .valid(wvalid), .ready(wready), .payload({wdata, wstrb}));

    vr_handshake_sva #(.NAME({NAME, ".B"}), .PAYLOAD_W(2)) u_b (
        .clk, .rst_n, .valid(bvalid), .ready(bready), .payload(bresp));

    vr_handshake_sva #(.NAME({NAME, ".AR"}), .PAYLOAD_W(ADDR_W + 3)) u_ar (
        .clk, .rst_n, .valid(arvalid), .ready(arready), .payload({araddr, arprot}));

    vr_handshake_sva #(.NAME({NAME, ".R"}), .PAYLOAD_W(DATA_W + 2)) u_r (
        .clk, .rst_n, .valid(rvalid), .ready(rready), .payload({rdata, rresp}));

    //--------------------------------------------------------------------------
    // R4, R5: response ordering. Handshake counters include every handshake
    // up to the previous edge, so a response VALID sampled at an edge must be
    // covered by a request handshake at an earlier edge.
    //--------------------------------------------------------------------------
    int unsigned aw_cnt, w_cnt, b_cnt, ar_cnt, r_cnt;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            aw_cnt <= 0;
            w_cnt  <= 0;
            b_cnt  <= 0;
            ar_cnt <= 0;
            r_cnt  <= 0;
        end else begin
            if (awvalid && awready) aw_cnt <= aw_cnt + 1;
            if (wvalid  && wready)  w_cnt  <= w_cnt  + 1;
            if (bvalid  && bready)  b_cnt  <= b_cnt  + 1;
            if (arvalid && arready) ar_cnt <= ar_cnt + 1;
            if (rvalid  && rready)  r_cnt  <= r_cnt  + 1;
        end
    end

    a_bvalid_after_aw: assert property (
        @(posedge clk) disable iff (!rst_n) bvalid |-> (aw_cnt > b_cnt)
    ) else $error("[%s] R4: BVALID before the AW handshake of the write", NAME);

    a_bvalid_after_w: assert property (
        @(posedge clk) disable iff (!rst_n) bvalid |-> (w_cnt > b_cnt)
    ) else $error("[%s] R4: BVALID before the W handshake of the write", NAME);

    a_rvalid_after_ar: assert property (
        @(posedge clk) disable iff (!rst_n) rvalid |-> (ar_cnt > r_cnt)
    ) else $error("[%s] R5: RVALID before the AR handshake of the read", NAME);

    //--------------------------------------------------------------------------
    // R6: AXI4-Lite response restrictions
    //--------------------------------------------------------------------------
    a_no_bresp_exokay: assert property (
        @(posedge clk) disable iff (!rst_n) bvalid |-> (bresp != RESP_EXOKAY)
    ) else $error("[%s] R6: EXOKAY on BRESP", NAME);

    a_no_rresp_exokay: assert property (
        @(posedge clk) disable iff (!rst_n) rvalid |-> (rresp != RESP_EXOKAY)
    ) else $error("[%s] R6: EXOKAY on RRESP", NAME);

    //--------------------------------------------------------------------------
    // Protocol scenario covers
    //--------------------------------------------------------------------------
    c_w_before_aw:      cover property (@(posedge clk) disable iff (!rst_n) w_cnt > aw_cnt);
    c_aw_before_w:      cover property (@(posedge clk) disable iff (!rst_n) aw_cnt > w_cnt);
    c_aw_w_same_cycle:  cover property (@(posedge clk) disable iff (!rst_n)
                                        awvalid && awready && wvalid && wready);
    c_wr_outstanding_2: cover property (@(posedge clk) disable iff (!rst_n) aw_cnt - b_cnt >= 2);
    c_rd_outstanding_2: cover property (@(posedge clk) disable iff (!rst_n) ar_cnt - r_cnt >= 2);
    c_b_and_r_together: cover property (@(posedge clk) disable iff (!rst_n) bvalid && rvalid);
    c_bresp_slverr:     cover property (@(posedge clk) disable iff (!rst_n) bvalid && bresp == 2'b10);
    c_rresp_slverr:     cover property (@(posedge clk) disable iff (!rst_n) rvalid && rresp == 2'b10);

endmodule
