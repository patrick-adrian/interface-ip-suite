//==============================================================================
//  Interface:    axil_regbank_hw_if
//  File:         axil_regbank_hw_if.sv
//  Description:  Hardware-side register interface of the DUT, as seen by the
//                testbench (simulation only).
//==============================================================================

interface axil_regbank_hw_if (input logic clk);

    import axil_regbank_tb_cfg_pkg::*;

    logic [NUM_REGS-1:0][DATA_W-1:0] reg_q;
    logic [NUM_REGS-1:0][DATA_W-1:0] reg_hw;
    logic [NUM_REGS-1:0]             reg_wr;
    logic [NUM_REGS-1:0]             reg_rd;

    clocking cb @(posedge clk);
        default input #1step;
        input reg_q, reg_hw, reg_wr, reg_rd;
    endclocking

endinterface
