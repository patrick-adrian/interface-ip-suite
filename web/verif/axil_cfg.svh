//==============================================================================
//  Class:        axil_cfg
//  Description:  AXI4-Lite agent configuration: real bus widths plus the
//                timing knobs that shape stimulus. Tests adjust the knobs to
//                target specific scenarios (back-to-back, heavy backpressure,
//                AW/W skew).
//==============================================================================

class axil_cfg;

    // Bus geometry of the DUT port (the interface itself is 64-bit wide).
    int unsigned addr_w = 32;
    int unsigned data_w = 32;   // AXI4-Lite allows 32 or 64.

    // Randomized transactions: probability (0..100) of a write.
    int unsigned write_pct = 50;

    // Randomized write strobes: probability (0..100) of each pattern class;
    // the remainder is a random partial pattern.
    int unsigned strb_full_pct   = 50;
    int unsigned strb_none_pct   = 10;
    int unsigned strb_single_pct = 20;

    // Request-channel VALID delays (cycles from when the driver may present a
    // request until VALID is asserted). zero_delay_pct selects back-to-back.
    int unsigned zero_delay_pct = 50;
    int unsigned addr_delay_max = 4;
    int unsigned data_delay_max = 4;

    // Response-channel READY: probability (0..100) that READY is high in a
    // given cycle.
    int unsigned bready_pct = 100;
    int unsigned rready_pct = 100;

    // Drive random payload while VALID is low, so a DUT that samples payload
    // without VALID is caught by the scoreboard.
    bit idle_garbage = 1;

    // Allow addresses that are not aligned to the data bus width. Byte lanes
    // below the address offset are then given WSTRB = 0.
    bit allow_unaligned = 0;

    // Cycles a blocking write()/read() waits for its response.
    int unsigned resp_timeout = 10000;

    function int unsigned data_bytes();
        return data_w / 8;
    endfunction

    function logic [63:0] addr_mask();
        return (addr_w >= 64) ? '1 : ((64'd1 << addr_w) - 64'd1);
    endfunction

    function logic [63:0] data_mask();
        return (data_w >= 64) ? '1 : ((64'd1 << data_w) - 64'd1);
    endfunction

    function logic [7:0] strb_mask();
        return 8'((16'd1 << data_bytes()) - 16'd1);
    endfunction

    function void validate();
        if (data_w != 32 && data_w != 64)
            ip_report::fatal("AXIL_CFG", $sformatf("data_w must be 32 or 64 (got %0d)", data_w));
        if (addr_w == 0 || addr_w > 64)
            ip_report::fatal("AXIL_CFG", $sformatf("addr_w must be 1..64 (got %0d)", addr_w));
        if (strb_full_pct + strb_none_pct + strb_single_pct > 100)
            ip_report::fatal("AXIL_CFG", "strobe class percentages exceed 100");
    endfunction

    function string convert2string();
        return $sformatf("addr_w=%0d data_w=%0d write=%0d%% zero_delay=%0d%% addr_dly<=%0d data_dly<=%0d bready=%0d%% rready=%0d%% unaligned=%0b",
                         addr_w, data_w, write_pct, zero_delay_pct, addr_delay_max, data_delay_max,
                         bready_pct, rready_pct, allow_unaligned);
    endfunction

endclass
