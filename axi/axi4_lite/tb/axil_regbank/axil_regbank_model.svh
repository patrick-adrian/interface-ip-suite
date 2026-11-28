//==============================================================================
//  Class:        axil_regbank_model
//  Description:  Transaction-level reference model of axil_regbank. Written
//                from the block specification (docs/axil_regbank.md), not
//                from the RTL.
//==============================================================================

class axil_regbank_model;

    logic [DATA_W-1:0] regs   [NUM_REGS];
    logic [DATA_W-1:0] mask   [NUM_REGS];
    logic [DATA_W-1:0] rst    [NUM_REGS];
    logic [DATA_W-1:0] hw     [NUM_REGS];

    // OKAY accesses per register, compared against reg_wr_o/reg_rd_o pulses.
    int unsigned       wr_count[NUM_REGS];
    int unsigned       rd_count[NUM_REGS];

    function new();
        for (int unsigned i = 0; i < NUM_REGS; i++) begin
            rst[i]      = RESET_VAL[i*DATA_W +: DATA_W];
            mask[i]     = WRITE_MASK[i*DATA_W +: DATA_W];
            hw[i]       = '0;
            wr_count[i] = 0;
            rd_count[i] = 0;
        end
        reset();
    endfunction

    function void reset();
        foreach (regs[i]) regs[i] = rst[i];
    endfunction

    // Byte-offset bits are ignored; an index at or beyond NUM_REGS is
    // unmapped.
    function bit decode(logic [63:0] addr, output int unsigned idx);
        logic [63:0] word;
        word = (addr & ((64'd1 << ADDR_W) - 64'd1)) >> $clog2(DATA_BYTES);
        idx  = int'(word);
        return word < 64'(NUM_REGS);
    endfunction

    function logic [DATA_W-1:0] value(int unsigned idx);
        return (regs[idx] & mask[idx]) | (hw[idx] & ~mask[idx]);
    endfunction

    function void write(int unsigned idx, logic [DATA_W-1:0] data, logic [DATA_BYTES-1:0] strb);
        logic [DATA_W-1:0] we;
        for (int b = 0; b < DATA_BYTES; b++) we[b*8 +: 8] = {8{strb[b]}};
        we &= mask[idx];
        regs[idx] = (regs[idx] & ~we) | (data & we);
        wr_count[idx]++;
    endfunction

    // Predicts the response (and read data) for a transaction and applies
    // its side effects.
    function void predict(axil_txn t, output logic [1:0] exp_resp, output logic [DATA_W-1:0] exp_data);
        int unsigned idx;
        bit          hit = decode(t.addr, idx);
        exp_resp = hit ? AXIL_OKAY : AXIL_SLVERR;
        exp_data = '0;
        if (!hit) return;
        if (t.kind == AXIL_WRITE) begin
            write(idx, t.data[DATA_W-1:0], t.strb[DATA_BYTES-1:0]);
        end else begin
            exp_data = value(idx);
            rd_count[idx]++;
        end
    endfunction

endclass
