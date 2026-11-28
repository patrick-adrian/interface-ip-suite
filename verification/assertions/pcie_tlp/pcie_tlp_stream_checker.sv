//==============================================================================
//  Module:       pcie_tlp_stream_checker
//  File:         pcie_tlp_stream_checker.sv
//  Description:  Passive checker for one TLP stream port (the suite's TLP
//                stream format, defined in pcie/README.md, "TLP stream").
//                Bind it to any port that uses the format. Simulation and
//                formal only.
//
//  These are interface rules of this repository, not PCI Express
//  requirements; the PCIe rules a block applies are checked by the block's
//  own assertions and scoreboard.
//
//  Rules checked:
//    T1  TVALID is low at every edge after the first at which reset is
//        sampled asserted. One edge of allowance lets a clocked source react
//        to an asynchronous reset; RTL sources with reset flops comply at
//        once, and block assertions check that strictly.
//    T2  TVALID held until handshake; TDATA (kept lanes), TKEEP, TLAST, and
//        USER stable while stalled; no X/Z (vr_handshake_sva).
//    T3  TKEEP is contiguous from lane 0.
//    T4  TKEEP is all ones on every beat but the last of a TLP.
//    T5  TKEEP is non-zero, except (ALLOW_EMPTY = 1) on a TLP's only beat.
//  Covers: single-beat TLP, multi-beat TLP, partial last beat, empty beat,
//          back-to-back TLPs, stall.
//==============================================================================

module pcie_tlp_stream_checker #(
    parameter int unsigned DATA_W      = 64,
    parameter int unsigned USER_W      = 1,     // Sideband held with the beat (e.g. a parsed header)
    parameter bit          ALLOW_EMPTY = 1'b0,
    parameter string       NAME        = "tlp_stream"
) (
    input logic                  clk,
    input logic                  rst_n,
    input logic                  tvalid,
    input logic                  tready,
    input logic [DATA_W-1:0]     tdata,
    input logic [DATA_W/32-1:0]  tkeep,
    input logic                  tlast,
    input logic [USER_W-1:0]     user
);

    localparam int unsigned N = DATA_W / 32;

    logic hs, sop_q, last_hs_q;
    logic [DATA_W-1:0] kept_data;

    assign hs = tvalid && tready;

    for (genvar i = 0; i < N; i++) begin : g_kept
        assign kept_data[i*32 +: 32] = tkeep[i] ? tdata[i*32 +: 32] : 32'h0;
    end

    // sop_q: the next beat starts a TLP.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sop_q     <= 1'b1;
            last_hs_q <= 1'b0;
        end else begin
            if (hs) sop_q <= tlast;
            last_hs_q <= hs && tlast;
        end
    end

    a_valid_in_reset: assert property (@(posedge clk) (!rst_n && $past(!rst_n)) |-> !tvalid)
        else $error("[%s] T1: TVALID high during reset", NAME);

    vr_handshake_sva #(
        .NAME      (NAME),
        .PAYLOAD_W (DATA_W + N + 1 + USER_W)
    ) u_handshake (
        .clk     (clk),
        .rst_n   (rst_n),
        .valid   (tvalid),
        .ready   (tready),
        .payload ({kept_data, tkeep, tlast, user})
    );

    a_keep_contiguous: assert property (@(posedge clk) disable iff (!rst_n)
        tvalid |-> ((tkeep & (tkeep + 1'b1)) == '0)
    ) else $error("[%s] T3: TKEEP not contiguous from lane 0: %b", NAME, tkeep);

    a_keep_full_unless_last: assert property (@(posedge clk) disable iff (!rst_n)
        (tvalid && !tlast) |-> (tkeep == '1)
    ) else $error("[%s] T4: partial TKEEP %b on a beat that is not the last", NAME, tkeep);

    a_keep_nonzero: assert property (@(posedge clk) disable iff (!rst_n)
        (tvalid && tkeep == '0) |-> (ALLOW_EMPTY && sop_q && tlast)
    ) else $error("[%s] T5: empty beat not allowed here", NAME);

    c_single_beat:  cover property (@(posedge clk) disable iff (!rst_n) hs && sop_q && tlast);
    c_multi_beat:   cover property (@(posedge clk) disable iff (!rst_n) hs && !sop_q && tlast);
    c_partial_last: cover property (@(posedge clk) disable iff (!rst_n)
                                    hs && tlast && tkeep != '1 && tkeep != '0);
    c_back_to_back: cover property (@(posedge clk) disable iff (!rst_n) hs && sop_q && last_hs_q);
    c_stall:        cover property (@(posedge clk) disable iff (!rst_n) tvalid && !tready);
    if (ALLOW_EMPTY) begin : g_empty_cov
        c_empty:    cover property (@(posedge clk) disable iff (!rst_n) hs && tkeep == '0);
    end

endmodule
