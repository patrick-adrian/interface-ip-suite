//==============================================================================
//  Package:      pcie_pkg
//  File:         pcie_pkg.sv
//  Description:  Types and encodings shared by the PCIe family: TLP header
//                field layouts, Fmt/Type encodings, the decoded TLP kind,
//                and receive error codes.
//
//  Reference:    PCI Express Base Specification, Revision 6.0, Non-Flit Mode,
//                "Transaction Layer Specification": "Common Packet Header
//                Fields for Non-Flit Mode", "Memory, I/O, and Configuration
//                Request Rules", "Completion Rules". See
//                docs/protocol_references.md.
//
//  Bit numbering: a header DW is held as a 32-bit word whose bits [31:24]
//  are the first byte of that DW on the link (the byte the specification
//  draws as "+0"), so bit 31 of DW0 is Fmt[2]. Payload data is not
//  reordered; see the block datasheets for stream byte order.
//==============================================================================

package pcie_pkg;

    // Each consumer uses a subset of these definitions.
    /* verilator lint_off UNUSEDPARAM */

    //--------------------------------------------------------------------------
    // Header DW layouts (spec bit numbering, see above)
    //--------------------------------------------------------------------------

    // DW0, common to all Non-Flit Mode TLPs ("Common Packet Header Fields for
    // Non-Flit Mode").
    typedef struct packed {
        logic [2:0] fmt;
        logic [4:0] tlp_type;
        logic       t9;         // Tag[9] (10-bit Tags)
        logic [2:0] tc;
        logic       t8;         // Tag[8] (10-bit Tags)
        logic       attr2;      // Attr[2], ID-Based Ordering
        logic       rsvd_17;    // Reserved; formerly Lightweight Notification (LN)
        logic       th;         // TLP Processing Hints present
        logic       td;         // TLP Digest (ECRC) present
        logic       ep;         // Poisoned
        logic [1:0] attr;       // Attr[1:0]: Relaxed Ordering, No Snoop
        logic [1:0] at;         // Address Type
        logic [9:0] length;     // Payload length in DW; 0 encodes 1024
    } tlp_dw0_t;

    // DW1 of Memory, I/O, Configuration, AtomicOp, and DMWr Requests. Tag[9:8]
    // are DW0 bits T9 and T8. In Memory Read and DMWr Requests with TH set,
    // the byte-enable byte carries ST[7:0] instead.
    typedef struct packed {
        logic [15:0] requester_id;
        logic [7:0]  tag;
        logic [3:0]  last_be;
        logic [3:0]  first_be;
    } tlp_req_dw1_t;

    // DW2 of Configuration Requests.
    typedef struct packed {
        logic [7:0] bus;
        logic [4:0] device;
        logic [2:0] function_num;
        logic [3:0] rsvd;
        logic [3:0] ext_reg_num;
        logic [5:0] reg_num;
        logic [1:0] rsvd_lo;
    } tlp_cfg_dw2_t;

    // DW1 and DW2 of Completions.
    typedef struct packed {
        logic [15:0] completer_id;
        logic [2:0]  status;
        logic        bcm;
        logic [11:0] byte_count;
    } tlp_cpl_dw1_t;

    typedef struct packed {
        logic [15:0] requester_id;
        logic [7:0]  tag;
        logic        rsvd;
        logic [6:0]  lower_addr;
    } tlp_cpl_dw2_t;

    //--------------------------------------------------------------------------
    // Fmt and Type encodings ("Fmt[2:0] and Type[4:0] Field Encodings")
    //--------------------------------------------------------------------------
    localparam logic [2:0] FMT_3DW_NO_DATA = 3'b000;
    localparam logic [2:0] FMT_4DW_NO_DATA = 3'b001;
    localparam logic [2:0] FMT_3DW_DATA    = 3'b010;
    localparam logic [2:0] FMT_4DW_DATA    = 3'b011;
    localparam logic [2:0] FMT_PREFIX      = 3'b100;    // 101, 110, 111 are Reserved

    localparam logic [4:0] TYPE_MEM        = 5'b0_0000; // MRd, MWr
    localparam logic [4:0] TYPE_MEM_LK     = 5'b0_0001; // MRdLk
    localparam logic [4:0] TYPE_IO         = 5'b0_0010; // IORd, IOWr
    localparam logic [4:0] TYPE_CFG0       = 5'b0_0100; // CfgRd0, CfgWr0
    localparam logic [4:0] TYPE_CFG1       = 5'b0_0101; // CfgRd1, CfgWr1
    localparam logic [4:0] TYPE_CPL        = 5'b0_1010; // Cpl, CplD
    localparam logic [4:0] TYPE_CPL_LK     = 5'b0_1011; // CplLk, CplDLk
    localparam logic [4:0] TYPE_FETCHADD   = 5'b0_1100;
    localparam logic [4:0] TYPE_SWAP       = 5'b0_1101;
    localparam logic [4:0] TYPE_CAS        = 5'b0_1110;
    localparam logic [4:0] TYPE_DMWR       = 5'b1_1011; // DMWr with data; deprecated TCfgRd without
    localparam logic [1:0] TYPE_MSG_HI     = 2'b10;     // Msg, MsgD: Type = 1_0rrr (rrr = routing)

    // Completion Status ("Completion Rules").
    localparam logic [2:0] CPL_SC          = 3'b000;
    localparam logic [2:0] CPL_UR          = 3'b001;
    localparam logic [2:0] CPL_RRS         = 3'b010;    // Request Retry Status (CRS before 6.0)
    localparam logic [2:0] CPL_CA          = 3'b100;

    //--------------------------------------------------------------------------
    // Decoded TLP kind (design definition, one value per Fmt/Type row)
    //--------------------------------------------------------------------------
    typedef enum logic [4:0] {
        TLP_MRD      = 5'd0,
        TLP_MRDLK    = 5'd1,
        TLP_MWR      = 5'd2,
        TLP_IORD     = 5'd3,
        TLP_IOWR     = 5'd4,
        TLP_CFGRD0   = 5'd5,
        TLP_CFGWR0   = 5'd6,
        TLP_CFGRD1   = 5'd7,
        TLP_CFGWR1   = 5'd8,
        TLP_MSG      = 5'd9,
        TLP_MSGD     = 5'd10,
        TLP_CPL      = 5'd11,
        TLP_CPLD     = 5'd12,
        TLP_CPLLK    = 5'd13,
        TLP_CPLDLK   = 5'd14,
        TLP_FETCHADD = 5'd15,
        TLP_SWAP     = 5'd16,
        TLP_CAS      = 5'd17,
        TLP_DMWR     = 5'd18,   // Deferrable Memory Write
        TLP_PREFIX   = 5'd19,   // Fmt = 100b: a TLP Prefix leads the TLP
        TLP_UNDEF    = 5'd20    // Reserved Fmt, or Fmt/Type combination not defined
    } tlp_kind_e;

    //--------------------------------------------------------------------------
    // Receive error codes (design definition). Every non-zero code is a
    // Malformed TLP in the specification's terms; the code says which rule
    // was broken. When several apply, the lowest non-zero code is reported.
    //--------------------------------------------------------------------------
    typedef enum logic [3:0] {
        TLP_ERR_NONE      = 4'd0,
        TLP_ERR_PREFIX    = 4'd1,   // TLP Prefix present (not supported)
        TLP_ERR_FMT_TYPE  = 4'd2,   // Reserved Fmt or undefined Fmt/Type
        TLP_ERR_TRUNCATED = 4'd3,   // TLP ended inside its header
        TLP_ERR_MPS       = 4'd4,   // Payload exceeds Max_Payload_Size
        TLP_ERR_LENGTH    = 4'd5,   // TLP size differs from header + Length + digest
        TLP_ERR_IO_CFG    = 4'd6,   // Optional: I/O or Configuration Request field rules
        TLP_ERR_BYTE_EN   = 4'd7,   // Optional: First/Last DW Byte Enable rules
        TLP_ERR_4KB       = 4'd8    // Optional: Memory Request crosses a 4-KB boundary
    } tlp_err_e;

    /* verilator lint_on UNUSEDPARAM */

endpackage
