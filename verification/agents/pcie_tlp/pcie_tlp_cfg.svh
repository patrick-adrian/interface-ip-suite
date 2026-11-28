//==============================================================================
//  Class:        pcie_tlp_cfg
//  Description:  TLP stream agent configuration: stream width, source timing
//                knobs, and the shape of randomized TLPs. Tests adjust the
//                knobs to target scenarios (back-to-back TLPs, gaps inside a
//                TLP, long payloads).
//==============================================================================

class pcie_tlp_cfg;

    // Stream width in bits: 64, 128, or 256 (the interface is 256 bits wide).
    int unsigned data_w = 64;

    // Source timing. valid_pct: probability (0..100) that the next beat is
    // presented in a given cycle, so lower values insert gaps inside and
    // between TLPs. tlp_gap_pct/tlp_gap_max add idle cycles before a TLP.
    int unsigned valid_pct   = 100;
    int unsigned tlp_gap_pct = 0;
    int unsigned tlp_gap_max = 4;

    // Drive random data while TVALID is low, so a DUT that samples without
    // TVALID is caught by the scoreboard.
    bit idle_garbage = 1;

    // Randomized TLPs (pcie_tlp_txn::randomize_legal)
    int unsigned max_payload_dw = 64;   // Cap on payload length, below MPS, to bound run time
    int unsigned max_read_dw    = 1024; // Cap on the Length of read requests
    int unsigned td_pct         = 30;   // TLP Digest present
    int unsigned ep_pct         = 10;   // Poisoned
    int unsigned hdr4_pct       = 50;   // 64-bit address, where the kind allows a choice
    tlp_kind_e   kinds[$];              // Kinds to draw from; empty means all defined kinds

    function int unsigned lanes();
        return data_w / 32;
    endfunction

    function void validate();
        if (data_w != 64 && data_w != 128 && data_w != 256)
            ip_report::fatal("PCIE_CFG", $sformatf("data_w must be 64, 128, or 256 (got %0d)", data_w));
        if (valid_pct == 0 || valid_pct > 100)
            ip_report::fatal("PCIE_CFG", "valid_pct must be 1..100");
        if (max_payload_dw == 0 || max_payload_dw > 1024 || max_read_dw == 0 || max_read_dw > 1024)
            ip_report::fatal("PCIE_CFG", "payload and read length caps must be 1..1024");
    endfunction

    function string convert2string();
        return $sformatf("data_w=%0d valid=%0d%% tlp_gap=%0d%%(<=%0d) max_payload_dw=%0d td=%0d%% ep=%0d%%",
                         data_w, valid_pct, tlp_gap_pct, tlp_gap_max, max_payload_dw, td_pct, ep_pct);
    endfunction

endclass
