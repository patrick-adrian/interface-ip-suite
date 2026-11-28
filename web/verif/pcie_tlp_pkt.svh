//==============================================================================
//  Class:        pcie_tlp_pkt
//  Description:  One TLP as observed on a stream: its DWs in order, in spec
//                bit numbering (byte 0 of each DW in bits [31:24]), with no
//                interpretation. Reference models work from this, so they
//                see exactly what the DUT received, malformed or not.
//==============================================================================

class pcie_tlp_pkt;

    static int unsigned next_id = 0;
    int unsigned        id;

    logic [31:0]        dws[$];
    int unsigned        beats;
    longint unsigned    start_cycle;    // First beat handshake
    longint unsigned    end_cycle;      // Last beat handshake

    function new();
        id = next_id++;
    endfunction

    function logic [31:0] dw(int unsigned i);
        return (i < dws.size()) ? dws[i] : 32'h0;
    endfunction

    function string convert2string();
        string s = $sformatf("pkt#%0d %0d DW, %0d beats:", id, dws.size(), beats);
        for (int i = 0; i < dws.size() && i < 6; i++) s = {s, $sformatf(" %h", dws[i])};
        if (dws.size() > 6) s = {s, " ..."};
        return s;
    endfunction

endclass
