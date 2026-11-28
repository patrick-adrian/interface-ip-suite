//==============================================================================
//  Module:       vr_handshake_sva
//  File:         vr_handshake_sva.sv
//  Description:  Protocol-agnostic checker for one VALID/READY channel
//                (AXI channels, AXI4-Stream, and similar). Simulation and
//                formal only; never instantiate in synthesizable RTL.
//
//  Rules checked (out of reset):
//    - Once VALID is asserted it stays asserted until the handshake.
//    - The payload is stable while VALID is asserted and READY is low.
//    - VALID is never X/Z; the payload is never X/Z while VALID is high.
//  Covers: handshake, stall (VALID && !READY), back-to-back handshakes.
//==============================================================================

module vr_handshake_sva #(
    parameter string       NAME      = "channel",
    parameter int unsigned PAYLOAD_W = 1
) (
    input logic                 clk,
    input logic                 rst_n,
    input logic                 valid,
    input logic                 ready,
    input logic [PAYLOAD_W-1:0] payload
);

    a_valid_held: assert property (
        @(posedge clk) disable iff (!rst_n)
        (valid && !ready) |=> valid
    ) else $error("[%s] VALID deasserted before handshake", NAME);

    a_payload_stable: assert property (
        @(posedge clk) disable iff (!rst_n)
        (valid && !ready) |=> $stable(payload)
    ) else $error("[%s] payload changed while VALID && !READY", NAME);

    a_valid_known: assert property (
        @(posedge clk) disable iff (!rst_n)
        !$isunknown(valid)
    ) else $error("[%s] VALID is X/Z", NAME);

    a_payload_known: assert property (
        @(posedge clk) disable iff (!rst_n)
        valid |-> !$isunknown(payload)
    ) else $error("[%s] payload is X/Z while VALID", NAME);

    c_handshake:    cover property (@(posedge clk) disable iff (!rst_n) valid && ready);
    c_stall:        cover property (@(posedge clk) disable iff (!rst_n) valid && !ready);
    c_back_to_back: cover property (@(posedge clk) disable iff (!rst_n)
                                    valid && ready && $past(valid && ready));

endmodule
