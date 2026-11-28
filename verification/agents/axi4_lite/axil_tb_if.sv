//==============================================================================
//  Interface:    axil_tb_if
//  File:         axil_tb_if.sv
//  Description:  AXI4-Lite verification interface (simulation only).
//
//  Signals are sized to the AXI4-Lite maximum (64-bit address and data). The
//  testbench top connects the low bits to the DUT; the agent configuration
//  (axil_cfg) carries the real widths. A fixed-width interface keeps the
//  agent classes unparameterized, which avoids Verilator 5.042 crashes on
//  parameterized virtual interfaces inside parameterized classes.
//
//  Timing convention (see docs/verification_strategy.md):
//    - advance with `IP_WAIT_CLK(vif) (ip_tb_macros.svh)
//    - sample through clocking block `cb` (input #1step: pre-edge values)
//    - drive with nonblocking assignments
//==============================================================================

interface axil_tb_if (input logic clk);

    logic        rst_n;

    logic        awvalid;
    logic        awready;
    logic [63:0] awaddr;
    logic [2:0]  awprot;

    logic        wvalid;
    logic        wready;
    logic [63:0] wdata;
    logic [7:0]  wstrb;

    logic        bvalid;
    logic        bready;
    logic [1:0]  bresp;

    logic        arvalid;
    logic        arready;
    logic [63:0] araddr;
    logic [2:0]  arprot;

    logic        rvalid;
    logic        rready;
    logic [63:0] rdata;
    logic [1:0]  rresp;

    clocking cb @(posedge clk);
        default input #1step;
        input rst_n;
        input awvalid, awready, awaddr, awprot;
        input wvalid, wready, wdata, wstrb;
        input bvalid, bready, bresp;
        input arvalid, arready, araddr, arprot;
        input rvalid, rready, rdata, rresp;
    endclocking

    modport manager (
        input  clk, rst_n,
        output awvalid, awaddr, awprot, wvalid, wdata, wstrb, bready, arvalid, araddr, arprot, rready,
        input  awready, wready, bvalid, bresp, arready, rvalid, rdata, rresp
    );

    modport subordinate (
        input  clk, rst_n,
        input  awvalid, awaddr, awprot, wvalid, wdata, wstrb, bready, arvalid, araddr, arprot, rready,
        output awready, wready, bvalid, bresp, arready, rvalid, rdata, rresp
    );

    modport monitor (clocking cb, input clk);

endinterface
