//==============================================================================
//  Package:      axi_pkg
//  File:         axi_pkg.sv
//  Description:  Encodings shared by every member of the AXI family
//                (AXI4, AXI4-Lite). Values are taken directly from the
//                AMBA AXI Protocol Specification (ARM IHI 0022).
//==============================================================================

package axi_pkg;

    // Each consumer uses a subset of these encodings.
    /* verilator lint_off UNUSEDPARAM */

    // xRESP encodings.
    typedef logic [1:0] axi_resp_t;

    localparam axi_resp_t AXI_RESP_OKAY   = 2'b00;
    localparam axi_resp_t AXI_RESP_EXOKAY = 2'b01;  // Not permitted on AXI4-Lite.
    localparam axi_resp_t AXI_RESP_SLVERR = 2'b10;
    localparam axi_resp_t AXI_RESP_DECERR = 2'b11;

    // AxPROT bit positions.
    typedef logic [2:0] axi_prot_t;

    localparam int unsigned AXI_PROT_PRIVILEGED  = 0;
    localparam int unsigned AXI_PROT_NONSECURE   = 1;
    localparam int unsigned AXI_PROT_INSTRUCTION = 2;

    /* verilator lint_on UNUSEDPARAM */

endpackage
