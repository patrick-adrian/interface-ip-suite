//==============================================================================
//  Package:      pcie_tlp_vip_pkg
//  File:         pcie_tlp_vip_pkg.sv
//  Description:  Reusable PCIe TLP stream verification IP (simulation only).
//                  pcie_tlp_cfg         agent configuration and timing knobs
//                  pcie_tlp_pkt         raw TLP as observed (DW list)
//                  pcie_tlp_txn         structured TLP for stimulus
//                  pcie_tlp_src_driver  active stream source
//                  pcie_tlp_monitor     passive stream monitor
//                  pcie_tlp_cov         TLP-level functional coverage
//
//  The Fmt/Type table here is written from the specification independently
//  of pcie_pkg's constants, so an encoding error in the RTL package shows up
//  as a mismatch. Kind and error enums are the RTL's output encoding and are
//  taken from pcie_pkg.
//==============================================================================

`include "ip_tb_macros.svh"

package pcie_tlp_vip_pkg;

    import ip_tb_pkg::*;
    import pcie_pkg::tlp_kind_e;
    import pcie_pkg::tlp_err_e;

    // Header DW <-> stream lane. Stream lanes carry bytes in link order
    // (byte 0 in bits [7:0]); header DWs use spec bit numbering (byte 0 in
    // bits [31:24]).
    function automatic logic [31:0] pcie_tlp_bswap(logic [31:0] d);
        return {d[7:0], d[15:8], d[23:16], d[31:24]};
    endfunction

    // Fmt/Type encodings of each kind (Revision 6.0, Non-Flit Mode, "Fmt[2:0]
    // and Type[4:0] Field Encodings").
    function automatic bit pcie_tlp_kind_matches(tlp_kind_e k, logic [2:0] fmt, logic [4:0] t);
        case (k)
            pcie_pkg::TLP_MRD:      return (fmt == 3'b000 || fmt == 3'b001) && t == 5'b00000;
            pcie_pkg::TLP_MRDLK:    return (fmt == 3'b000 || fmt == 3'b001) && t == 5'b00001;
            pcie_pkg::TLP_MWR:      return (fmt == 3'b010 || fmt == 3'b011) && t == 5'b00000;
            pcie_pkg::TLP_IORD:     return fmt == 3'b000 && t == 5'b00010;
            pcie_pkg::TLP_IOWR:     return fmt == 3'b010 && t == 5'b00010;
            pcie_pkg::TLP_CFGRD0:   return fmt == 3'b000 && t == 5'b00100;
            pcie_pkg::TLP_CFGWR0:   return fmt == 3'b010 && t == 5'b00100;
            pcie_pkg::TLP_CFGRD1:   return fmt == 3'b000 && t == 5'b00101;
            pcie_pkg::TLP_CFGWR1:   return fmt == 3'b010 && t == 5'b00101;
            pcie_pkg::TLP_MSG:      return fmt == 3'b001 && t[4:3] == 2'b10;
            pcie_pkg::TLP_MSGD:     return fmt == 3'b011 && t[4:3] == 2'b10;
            pcie_pkg::TLP_CPL:      return fmt == 3'b000 && t == 5'b01010;
            pcie_pkg::TLP_CPLD:     return fmt == 3'b010 && t == 5'b01010;
            pcie_pkg::TLP_CPLLK:    return fmt == 3'b000 && t == 5'b01011;
            pcie_pkg::TLP_CPLDLK:   return fmt == 3'b010 && t == 5'b01011;
            pcie_pkg::TLP_FETCHADD: return (fmt == 3'b010 || fmt == 3'b011) && t == 5'b01100;
            pcie_pkg::TLP_SWAP:     return (fmt == 3'b010 || fmt == 3'b011) && t == 5'b01101;
            pcie_pkg::TLP_CAS:      return (fmt == 3'b010 || fmt == 3'b011) && t == 5'b01110;
            pcie_pkg::TLP_DMWR:     return (fmt == 3'b010 || fmt == 3'b011) && t == 5'b11011;
            pcie_pkg::TLP_PREFIX:   return fmt == 3'b100;
            default:                return 1'b0;
        endcase
    endfunction

    localparam int unsigned PCIE_TLP_NUM_KINDS = 21;    // Including PREFIX and UNDEF (the last two)

    // Memory Read and DMWr Requests with TH set carry ST[7:0] in place of the
    // byte enables ("First/Last DW Byte Enables Rules").
    function automatic bit pcie_tlp_be_is_st(tlp_kind_e k, logic th);
        return th && (k == pcie_pkg::TLP_MRD || k == pcie_pkg::TLP_MRDLK || k == pcie_pkg::TLP_DMWR);
    endfunction

    function automatic tlp_kind_e pcie_tlp_decode_kind(logic [2:0] fmt, logic [4:0] t);
        for (int k = 0; k < PCIE_TLP_NUM_KINDS - 1; k++)
            if (pcie_tlp_kind_matches(tlp_kind_e'(k), fmt, t)) return tlp_kind_e'(k);
        return pcie_pkg::TLP_UNDEF;
    endfunction

    // Well-formed kinds (everything but PREFIX and UNDEF).
    function automatic bit pcie_tlp_is_defined(tlp_kind_e k);
        return k != pcie_pkg::TLP_PREFIX && k != pcie_pkg::TLP_UNDEF;
    endfunction

    function automatic string pcie_tlp_kind_name(tlp_kind_e k);
        string s = k.name();
        return s.substr(4, s.len() - 1);     // Drop "TLP_"
    endfunction

    function automatic string pcie_tlp_err_name(tlp_err_e e);
        string s = e.name();
        return s.substr(8, s.len() - 1);     // Drop "TLP_ERR_"
    endfunction

    `include "pcie_tlp_cfg.svh"
    `include "pcie_tlp_pkt.svh"
    `include "pcie_tlp_txn.svh"
    `include "pcie_tlp_src_driver.svh"
    `include "pcie_tlp_monitor.svh"
    `include "pcie_tlp_cov.svh"

endpackage
