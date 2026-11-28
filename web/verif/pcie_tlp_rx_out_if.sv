//==============================================================================
//  Interface:    pcie_tlp_rx_out_if
//  File:         pcie_tlp_rx_out_if.sv
//  Description:  DUT output side as seen by the testbench (simulation only):
//                the parsed payload stream with its header sideband, and the
//                Max_Payload_Size configuration input. Stream signals are
//                256 bits wide; the testbench top connects the low lanes.
//==============================================================================

interface pcie_tlp_rx_out_if (input logic clk);

    logic         rst_n;        // Copy of the DUT reset, for sampling
    logic         tvalid;
    logic         tready;
    logic [255:0] tdata;
    logic [7:0]   tkeep;
    logic         tlast;
    logic [127:0] hdr;
    logic [4:0]   kind;
    logic [3:0]   err;

    logic [2:0]   max_payload;

    clocking cb @(posedge clk);
        default input #1step;
        input rst_n, tvalid, tready, tdata, tkeep, tlast, hdr, kind, err, max_payload;
    endclocking

endinterface
