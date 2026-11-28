//==============================================================================
//  Interface:    pcie_tlp_tb_if
//  File:         pcie_tlp_tb_if.sv
//  Description:  TLP stream verification interface (simulation only).
//
//  Stream format (see pcie/README.md, "TLP stream"): DW lanes, byte k of a
//  beat at tdata[8k +: 8] in link transmission order, one tkeep bit per DW,
//  tlast on the final beat of a TLP.
//
//  Signals are sized to the widest supported stream (256 bits, 8 DW). The
//  testbench top connects the low lanes to the DUT and the agent
//  configuration (pcie_tlp_cfg) carries the real width. A fixed-width
//  interface keeps the agent classes unparameterized, which avoids crashes
//  in Verilator 5.042 on parameterized virtual interfaces inside
//  parameterized classes.
//
//  Timing convention (see docs/verification_strategy.md):
//    - advance with `IP_WAIT_CLK(vif) (ip_tb_macros.svh)
//    - sample through clocking block `cb` (input #1step: pre-edge values)
//    - drive with nonblocking assignments
//==============================================================================

interface pcie_tlp_tb_if (input logic clk);

    logic         rst_n;

    logic         tvalid;
    logic         tready;
    logic [255:0] tdata;
    logic [7:0]   tkeep;
    logic         tlast;

    clocking cb @(posedge clk);
        default input #1step;
        input rst_n;
        input tvalid, tready, tdata, tkeep, tlast;
    endclocking

    modport source (
        input  clk, rst_n, tready,
        output tvalid, tdata, tkeep, tlast
    );

    modport sink (
        input  clk, rst_n, tvalid, tdata, tkeep, tlast,
        output tready
    );

    modport monitor (clocking cb, input clk);

endinterface
