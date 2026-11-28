//==============================================================================
//  Class:        axil_txn
//  Description:  One AXI4-Lite transaction. The same class carries stimulus
//                (driver) and observations (monitor).
//
//  Randomization convention (docs/verification_strategy.md):
//    - Legality rules are hard constraints.
//    - The distribution of kind, address, strobe pattern, and delays is
//      chosen in pre_randomize() with $urandom and pinned by constraints.
//      The 5.042 Verilator release ignores `dist`, and its solver's solutions
//      are far from uniform (measured over 1000 calls: 74% reads with kind
//      unconstrained; with the offset fixed, 16% of addresses in the top
//      word of a 64-word space).
//    - Shape stimulus through axil_cfg knobs and the addr_lo/addr_hi range,
//      not inline constraints on kind/addr/strb (they would conflict with
//      the picks). Inline constraints on data and prot are fine.
//==============================================================================

class axil_txn;

    static int unsigned next_id = 0;
    int unsigned        id;

    // Stimulus / observed payload
    rand axil_kind_e    kind;
    rand bit [63:0]     addr;
    rand bit [63:0]     data;       // WDATA for writes, RDATA for reads
    rand bit [7:0]      strb;       // WSTRB (writes only)
    rand bit [2:0]      prot;

    // Driver timing: cycles before AxVALID / WVALID are asserted
    int unsigned        addr_delay;
    int unsigned        data_delay;

    // Response and observed timing
    logic [1:0]         resp;
    longint unsigned    addr_cycle;         // AW/AR handshake
    longint unsigned    data_cycle;         // W handshake
    longint unsigned    resp_valid_cycle;   // first cycle BVALID/RVALID sampled high
    longint unsigned    resp_cycle;         // B/R handshake
    bit                 done;

    // Address range for randomization: the address is drawn uniformly from
    // the bus words that overlap [addr_lo, addr_hi].
    bit [63:0]          addr_lo         = 64'd0;
    bit [63:0]          addr_hi         = '1;

    // Shaping state copied from axil_cfg by configure()
    bit [63:0]          addr_mask       = 64'hFFFF_FFFF;
    bit [63:0]          data_mask       = 64'hFFFF_FFFF;
    bit [7:0]           strb_mask       = 8'h0F;
    int unsigned        addr_lsb        = 2;        // log2(data bytes)
    bit                 allow_unaligned = 0;
    int unsigned        write_pct       = 50;
    int unsigned        strb_full_pct   = 50;
    int unsigned        strb_none_pct   = 10;
    int unsigned        strb_single_pct = 20;
    int unsigned        zero_delay_pct  = 50;
    int unsigned        addr_delay_max  = 4;
    int unsigned        data_delay_max  = 4;

    // Picked in pre_randomize()
    bit                 pick_write;
    bit [63:0]          pick_addr;
    bit [7:0]           pick_strb;

    constraint c_addr_in_range { (addr & ~addr_mask) == 0; }
    constraint c_data_width    { (data & ~data_mask) == 0; }
    constraint c_kind          { kind == (pick_write ? AXIL_WRITE : AXIL_READ); }
    constraint c_addr          { addr == pick_addr; }
    // pick_strb already excludes lanes outside the bus and, for an unaligned
    // address, lanes below the offset (they carry no valid data).
    constraint c_strb          { kind == AXIL_WRITE -> strb == pick_strb;
                                 kind == AXIL_READ  -> strb == 0; }

    function new();
        id = next_id++;
    endfunction

    function void configure(axil_cfg cfg);
        addr_mask       = cfg.addr_mask();
        data_mask       = cfg.data_mask();
        strb_mask       = cfg.strb_mask();
        addr_lsb        = $clog2(cfg.data_bytes());
        allow_unaligned = cfg.allow_unaligned;
        write_pct       = cfg.write_pct;
        strb_full_pct   = cfg.strb_full_pct;
        strb_none_pct   = cfg.strb_none_pct;
        strb_single_pct = cfg.strb_single_pct;
        zero_delay_pct  = cfg.zero_delay_pct;
        addr_delay_max  = cfg.addr_delay_max;
        data_delay_max  = cfg.data_delay_max;
    endfunction

    function void set_addr_range(bit [63:0] lo, bit [63:0] hi);
        addr_lo = lo;
        addr_hi = hi;
    endfunction

    static function bit [63:0] urandom64();
        return {$urandom, $urandom};
    endfunction

    // Uniform in [lo, hi].
    static function bit [63:0] urandom64_range(bit [63:0] lo, bit [63:0] hi);
        bit [63:0] span = hi - lo + 64'd1;
        if (span == 0) return urandom64();          // full 64-bit range
        return lo + (urandom64() % span);
    endfunction

    protected function int unsigned pick_delay(int unsigned max);
        if (max == 0 || $urandom_range(0, 99) < zero_delay_pct) return 0;
        return $urandom_range(1, max);
    endfunction

    function void pre_randomize();
        bit [63:0]   hi = (addr_hi & addr_mask);
        bit [63:0]   lo = (addr_lo > hi) ? hi : addr_lo;
        bit [63:0]   offset;
        bit [7:0]    lanes;
        int unsigned n_lanes;
        int unsigned r;
        int unsigned k;

        pick_write = $urandom_range(0, 99) < write_pct;

        offset    = allow_unaligned ? 64'($urandom_range(0, (1 << addr_lsb) - 1)) : 64'd0;
        pick_addr = (urandom64_range(lo >> addr_lsb, hi >> addr_lsb) << addr_lsb) | offset;

        // Lanes that may be strobed: on the bus and at or above the offset.
        lanes   = strb_mask & ~8'((16'd1 << offset[2:0]) - 16'd1);
        n_lanes = $countones(lanes);
        r       = $urandom_range(0, 99);
        if (r < strb_full_pct) begin
            pick_strb = lanes;
        end else if (r < strb_full_pct + strb_none_pct) begin
            pick_strb = 8'h00;
        end else if (r < strb_full_pct + strb_none_pct + strb_single_pct) begin
            pick_strb = 8'h00;
            k = $urandom_range(0, n_lanes - 1);
            for (int b = 0; b < 8; b++) begin
                if (lanes[b]) begin
                    if (k == 0) pick_strb[b] = 1'b1;
                    k--;
                end
            end
        end else begin
            pick_strb = 8'($urandom) & lanes;
        end

        addr_delay = pick_delay(addr_delay_max);
        data_delay = pick_delay(data_delay_max);
    endfunction

    // Builds a transaction without the solver, for directed stimulus.
    static function axil_txn make(axil_cfg cfg, axil_kind_e kind, logic [63:0] addr,
                                  logic [63:0] data = '0, logic [7:0] strb = 8'hFF,
                                  int unsigned addr_delay = 0, int unsigned data_delay = 0);
        axil_txn t = new();
        t.configure(cfg);
        t.kind       = kind;
        t.addr       = addr & cfg.addr_mask();
        t.data       = (kind == AXIL_WRITE) ? (data & cfg.data_mask()) : '0;
        t.strb       = (kind == AXIL_WRITE) ? (strb & cfg.strb_mask()) : '0;
        t.prot       = 3'b000;
        t.addr_delay = addr_delay;
        t.data_delay = data_delay;
        return t;
    endfunction

    function string convert2string();
        if (kind == AXIL_WRITE)
            return $sformatf("#%0d WRITE addr=%h data=%h strb=%b prot=%b resp=%s",
                             id, addr, data, strb, prot, axil_resp_name(resp));
        return $sformatf("#%0d READ  addr=%h data=%h prot=%b resp=%s",
                         id, addr, data, prot, axil_resp_name(resp));
    endfunction

endclass
