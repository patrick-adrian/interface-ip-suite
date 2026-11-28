//==============================================================================
//  Class:        pcie_tlp_rx_out
//  Description:  One parsed TLP as observed on the DUT output: payload DWs
//                (spec bit numbering, like pcie_tlp_pkt), the header
//                sideband from the first beat, the error code from the last
//                beat, and flags for sideband that changed between beats.
//==============================================================================

class pcie_tlp_rx_out;

    logic [31:0]     payload[$];
    int unsigned     beats;
    logic [127:0]    hdr;
    tlp_kind_e       kind;
    tlp_err_e        err;
    bit              sideband_changed;  // hdr or kind differed between beats
    bit              stalled;           // Some beat waited for TREADY
    longint unsigned start_cycle;
    longint unsigned end_cycle;

    function logic [31:0] hdr_dw(int unsigned i);
        return hdr[i*32 +: 32];
    endfunction

    function string convert2string();
        return $sformatf("out %s err=%s payload=%0d DW beats=%0d hdr=%h_%h_%h_%h",
                         pcie_tlp_kind_name(kind), pcie_tlp_err_name(err), payload.size(), beats,
                         hdr_dw(0), hdr_dw(1), hdr_dw(2), hdr_dw(3));
    endfunction

endclass
