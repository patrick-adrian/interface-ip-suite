//==============================================================================
//  Module:       axil_regbank_sva
//  File:         axil_regbank_sva.sv
//  Description:  Block-specific assertions for axil_regbank (the generic
//                AXI4-Lite rules are in axil_protocol_checker). Bound to the
//                RTL by axil_regbank_bind.sv; simulation and formal only.
//
//  Rules checked:
//    S1  reg_wr_o / reg_rd_o are one-hot or zero.
//    S2  A reg_wr_o pulse coincides with an OKAY write response on B.
//    S3  A reg_rd_o pulse coincides with an OKAY read response on R.
//    S4  Bits with WRITE_MASK = 0 always reflect reg_hw_i.
//    S5  Writable bits of reg_q_o change only with that register's reg_wr_o.
//==============================================================================

module axil_regbank_sva #(
    parameter int unsigned                 DATA_W     = 32,
    parameter int unsigned                 NUM_REGS   = 16,
    parameter logic [NUM_REGS*DATA_W-1:0]  WRITE_MASK = '1
) (
    input logic                             clk,
    input logic                             rst_n,
    input logic                             bvalid,
    input logic [1:0]                       bresp,
    input logic                             rvalid,
    input logic [1:0]                       rresp,
    input logic [NUM_REGS-1:0][DATA_W-1:0]  reg_q,
    input logic [NUM_REGS-1:0][DATA_W-1:0]  reg_hw,
    input logic [NUM_REGS-1:0]              reg_wr,
    input logic [NUM_REGS-1:0]              reg_rd,
    // Internal state, for covers only
    input logic                             wr_fire,
    input logic                             rd_fire,
    input logic                             wr_hit,
    input logic                             rd_hit,
    input logic                             aw_held,
    input logic                             w_held,
    input logic                             bready
);

    localparam logic [1:0] OKAY = 2'b00;

    a_wr_onehot: assert property (@(posedge clk) disable iff (!rst_n) $onehot0(reg_wr))
        else $error("[axil_regbank] S1: reg_wr_o not one-hot: %b", reg_wr);

    a_rd_onehot: assert property (@(posedge clk) disable iff (!rst_n) $onehot0(reg_rd))
        else $error("[axil_regbank] S1: reg_rd_o not one-hot: %b", reg_rd);

    a_wr_pulse_with_okay: assert property (
        @(posedge clk) disable iff (!rst_n) (|reg_wr) |-> (bvalid && bresp == OKAY)
    ) else $error("[axil_regbank] S2: reg_wr_o pulse without OKAY write response");

    a_rd_pulse_with_okay: assert property (
        @(posedge clk) disable iff (!rst_n) (|reg_rd) |-> (rvalid && rresp == OKAY)
    ) else $error("[axil_regbank] S3: reg_rd_o pulse without OKAY read response");

    for (genvar i = 0; i < NUM_REGS; i++) begin : g_reg
        localparam logic [DATA_W-1:0] MASK = WRITE_MASK[i*DATA_W +: DATA_W];

        a_hw_bits: assert property (
            @(posedge clk) disable iff (!rst_n) ((reg_q[i] ^ reg_hw[i]) & ~MASK) == '0
        ) else $error("[axil_regbank] S4: reg %0d read-only bits differ from reg_hw_i", i);

        a_sw_bits_change_on_write: assert property (
            @(posedge clk) disable iff (!rst_n) !$stable(reg_q[i] & MASK) |-> reg_wr[i]
        ) else $error("[axil_regbank] S5: reg %0d writable bits changed without a write", i);
    end

    c_wr_rd_same_cycle: cover property (@(posedge clk) disable iff (!rst_n)
                                        wr_fire && rd_fire && wr_hit && rd_hit);
    c_aw_waits_for_w:   cover property (@(posedge clk) disable iff (!rst_n) aw_held && !w_held);
    c_w_waits_for_aw:   cover property (@(posedge clk) disable iff (!rst_n) w_held && !aw_held);
    c_both_held_b_full: cover property (@(posedge clk) disable iff (!rst_n)
                                        aw_held && w_held && bvalid && !bready);

endmodule
