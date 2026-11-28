//==============================================================================
//  Module:       axil_regbank
//  File:         axil_regbank.sv
//  Description:  AXI4-Lite subordinate exposing NUM_REGS memory-mapped
//                registers. Each register bit is either software-writable
//                storage or a read-only view of a hardware input, selected
//                per bit by WRITE_MASK. See ../docs/axil_regbank.md.
//
//  Throughput:   One write and one read per cycle (independently) while the
//                manager keeps BREADY/RREADY high.
//  Latency:      BVALID/RVALID assert the cycle after the request completes.
//==============================================================================

module axil_regbank #(
    parameter int unsigned                      ADDR_W     = 12,
    parameter int unsigned                      DATA_W     = 32,
    parameter int unsigned                      NUM_REGS   = 16,
    // Per-register values, register i at bits [i*DATA_W +: DATA_W].
    parameter logic [NUM_REGS*DATA_W-1:0]       RESET_VAL  = '0,
    parameter logic [NUM_REGS*DATA_W-1:0]       WRITE_MASK = '1
) (
    input  logic                                clk_i,
    input  logic                                rst_ni,

    // AXI4-Lite subordinate port
    // AxADDR byte-offset bits and AxPROT are accepted but not used: WSTRB
    // selects byte lanes, and the register bank applies no access control.
    /* verilator lint_off UNUSEDSIGNAL */
    input  logic                                s_axil_awvalid,
    output logic                                s_axil_awready,
    input  logic [ADDR_W-1:0]                   s_axil_awaddr,
    input  logic [2:0]                          s_axil_awprot,
    /* verilator lint_on UNUSEDSIGNAL */

    input  logic                                s_axil_wvalid,
    output logic                                s_axil_wready,
    input  logic [DATA_W-1:0]                   s_axil_wdata,
    input  logic [DATA_W/8-1:0]                 s_axil_wstrb,

    output logic                                s_axil_bvalid,
    input  logic                                s_axil_bready,
    output logic [1:0]                          s_axil_bresp,

    /* verilator lint_off UNUSEDSIGNAL */
    input  logic                                s_axil_arvalid,
    output logic                                s_axil_arready,
    input  logic [ADDR_W-1:0]                   s_axil_araddr,
    input  logic [2:0]                          s_axil_arprot,
    /* verilator lint_on UNUSEDSIGNAL */

    output logic                                s_axil_rvalid,
    input  logic                                s_axil_rready,
    output logic [DATA_W-1:0]                   s_axil_rdata,
    output logic [1:0]                          s_axil_rresp,

    // Hardware-side register interface
    output logic [NUM_REGS-1:0][DATA_W-1:0]     reg_q_o,    // Software-visible value of each register.
    input  logic [NUM_REGS-1:0][DATA_W-1:0]     reg_hw_i,   // Source for bits where WRITE_MASK is 0.
    output logic [NUM_REGS-1:0]                 reg_wr_o,   // Pulses with the updated reg_q_o after an OKAY write.
    output logic [NUM_REGS-1:0]                 reg_rd_o    // Pulses with RVALID after an OKAY read.
);

    //--------------------------------------------------------------------------
    // Derived parameters and elaboration-time checks
    //--------------------------------------------------------------------------
    localparam int unsigned STRB_W      = DATA_W / 8;
    localparam int unsigned OFFSET_W    = $clog2(STRB_W);
    localparam int unsigned WORD_ADDR_W = ADDR_W - OFFSET_W;
    localparam int unsigned IDX_W       = (NUM_REGS > 1) ? $clog2(NUM_REGS) : 1;

    if (DATA_W != 32 && DATA_W != 64) begin : g_bad_data_w
        $fatal(1, "axil_regbank: AXI4-Lite requires DATA_W of 32 or 64 (got %0d)", DATA_W);
    end
    if (NUM_REGS < 1) begin : g_bad_num_regs
        $fatal(1, "axil_regbank: NUM_REGS must be at least 1");
    end
    if (ADDR_W <= OFFSET_W || ADDR_W > 64) begin : g_bad_addr_w
        $fatal(1, "axil_regbank: ADDR_W (%0d) must be in (%0d, 64]", ADDR_W, OFFSET_W);
    end
    if (ADDR_W <= 32 && (64'(NUM_REGS) << OFFSET_W) > (64'd1 << ADDR_W)) begin : g_bad_map
        $fatal(1, "axil_regbank: %0d registers do not fit in a %0d-bit address space", NUM_REGS, ADDR_W);
    end

    //--------------------------------------------------------------------------
    // Address decode on the word address (byte-offset bits dropped).
    //--------------------------------------------------------------------------
    typedef logic [WORD_ADDR_W-1:0] word_addr_t;

    function automatic logic word_hit(input word_addr_t word);
        return 64'(word) < 64'(NUM_REGS);
    endfunction

    //--------------------------------------------------------------------------
    // Write path
    //
    // AW and W are accepted independently into one-entry holding registers so
    // either may arrive first. A write fires as soon as both are available
    // (held or handshaking this cycle) and the B channel can take a response.
    // READY outputs depend only on local state: there is no combinational
    // path from any input to any output, as the AXI specification requires.
    //--------------------------------------------------------------------------
    logic                aw_held_q, w_held_q;
    word_addr_t          aw_word_q;
    logic [DATA_W-1:0]   w_data_q;
    logic [STRB_W-1:0]   w_strb_q;
    logic                bvalid_q;
    axi_pkg::axi_resp_t           bresp_q;

    logic                aw_hs, w_hs, aw_avail, w_avail, b_free, wr_fire;
    word_addr_t          wr_word;
    logic [DATA_W-1:0]   wr_data;
    logic [STRB_W-1:0]   wr_strb;
    logic                wr_hit;
    logic [IDX_W-1:0]    wr_idx;
    logic [DATA_W-1:0]   wr_byte_mask;

    assign s_axil_awready = ~aw_held_q;
    assign s_axil_wready  = ~w_held_q;

    assign aw_hs    = s_axil_awvalid & s_axil_awready;
    assign w_hs     = s_axil_wvalid  & s_axil_wready;
    assign aw_avail = aw_held_q | aw_hs;
    assign w_avail  = w_held_q  | w_hs;
    assign b_free   = ~bvalid_q | s_axil_bready;
    assign wr_fire  = aw_avail & w_avail & b_free;

    assign wr_word  = aw_held_q ? aw_word_q : s_axil_awaddr[ADDR_W-1:OFFSET_W];
    assign wr_data  = w_held_q  ? w_data_q  : s_axil_wdata;
    assign wr_strb  = w_held_q  ? w_strb_q  : s_axil_wstrb;
    assign wr_hit   = word_hit(wr_word);
    assign wr_idx   = wr_word[IDX_W-1:0];

    always_comb begin
        for (int b = 0; b < STRB_W; b++) begin
            wr_byte_mask[b*8 +: 8] = {8{wr_strb[b]}};
        end
    end

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            aw_held_q <= 1'b0;
            w_held_q  <= 1'b0;
            bvalid_q  <= 1'b0;
            bresp_q   <= axi_pkg::AXI_RESP_OKAY;
        end else begin
            aw_held_q <= aw_avail & ~wr_fire;
            w_held_q  <= w_avail  & ~wr_fire;
            if (wr_fire) begin
                bvalid_q <= 1'b1;
                bresp_q  <= wr_hit ? axi_pkg::AXI_RESP_OKAY : axi_pkg::AXI_RESP_SLVERR;
            end else if (s_axil_bready) begin
                bvalid_q <= 1'b0;
            end
        end
    end

    // Payload holding registers are qualified by aw_held_q / w_held_q and
    // need no reset.
    always_ff @(posedge clk_i) begin
        if (aw_hs) aw_word_q <= s_axil_awaddr[ADDR_W-1:OFFSET_W];
        if (w_hs) begin
            w_data_q <= s_axil_wdata;
            w_strb_q <= s_axil_wstrb;
        end
    end

    assign s_axil_bvalid = bvalid_q;
    assign s_axil_bresp  = bresp_q;

    //--------------------------------------------------------------------------
    // Register storage. Bits with WRITE_MASK = 0 never change from RESET_VAL,
    // so synthesis removes those flops; their read value comes from reg_hw_i.
    //--------------------------------------------------------------------------
    logic [NUM_REGS-1:0][DATA_W-1:0] regs_q;
    logic [NUM_REGS-1:0]             reg_wr_q;

    for (genvar i = 0; i < NUM_REGS; i++) begin : g_reg
        localparam logic [DATA_W-1:0] RST  = RESET_VAL[i*DATA_W +: DATA_W];
        localparam logic [DATA_W-1:0] MASK = WRITE_MASK[i*DATA_W +: DATA_W];

        logic [DATA_W-1:0] bit_we;
        logic              sel;

        assign sel    = wr_fire && wr_hit && (wr_idx == IDX_W'(i));
        assign bit_we = wr_byte_mask & MASK;

        always_ff @(posedge clk_i or negedge rst_ni) begin
            if (!rst_ni) begin
                regs_q[i]   <= RST;
                reg_wr_q[i] <= 1'b0;
            end else begin
                reg_wr_q[i] <= sel;
                if (sel) begin
                    regs_q[i] <= (regs_q[i] & ~bit_we) | (wr_data & bit_we);
                end
            end
        end

        assign reg_q_o[i] = (regs_q[i] & MASK) | (reg_hw_i[i] & ~MASK);
    end

    assign reg_wr_o = reg_wr_q;

    //--------------------------------------------------------------------------
    // Read path
    //
    // AR is accepted into a one-entry holding register. A read fires when an
    // address is available and the R channel can take data. Read data is the
    // register value in the firing cycle; a write firing in the same cycle
    // becomes visible to the next read.
    //--------------------------------------------------------------------------
    logic                ar_held_q;
    word_addr_t          ar_word_q;
    logic                rvalid_q;
    logic [DATA_W-1:0]   rdata_q;
    axi_pkg::axi_resp_t           rresp_q;
    logic [NUM_REGS-1:0] reg_rd_q;

    logic                ar_hs, ar_avail, r_free, rd_fire;
    word_addr_t          rd_word;
    logic                rd_hit;
    logic [IDX_W-1:0]    rd_idx;

    assign s_axil_arready = ~ar_held_q;

    assign ar_hs    = s_axil_arvalid & s_axil_arready;
    assign ar_avail = ar_held_q | ar_hs;
    assign r_free   = ~rvalid_q | s_axil_rready;
    assign rd_fire  = ar_avail & r_free;

    assign rd_word  = ar_held_q ? ar_word_q : s_axil_araddr[ADDR_W-1:OFFSET_W];
    assign rd_hit   = word_hit(rd_word);
    assign rd_idx   = rd_word[IDX_W-1:0];

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            ar_held_q <= 1'b0;
            rvalid_q  <= 1'b0;
            rresp_q   <= axi_pkg::AXI_RESP_OKAY;
            rdata_q   <= '0;
            reg_rd_q  <= '0;
        end else begin
            ar_held_q <= ar_avail & ~rd_fire;
            reg_rd_q  <= '0;
            if (rd_fire) begin
                rvalid_q <= 1'b1;
                if (rd_hit) begin
                    rdata_q          <= reg_q_o[rd_idx];
                    rresp_q          <= axi_pkg::AXI_RESP_OKAY;
                    reg_rd_q[rd_idx] <= 1'b1;
                end else begin
                    rdata_q          <= '0;
                    rresp_q          <= axi_pkg::AXI_RESP_SLVERR;
                end
            end else if (s_axil_rready) begin
                rvalid_q <= 1'b0;
            end
        end
    end

    always_ff @(posedge clk_i) begin
        if (ar_hs) ar_word_q <= s_axil_araddr[ADDR_W-1:OFFSET_W];
    end

    assign s_axil_rvalid = rvalid_q;
    assign s_axil_rdata  = rdata_q;
    assign s_axil_rresp  = rresp_q;
    assign reg_rd_o      = reg_rd_q;

endmodule
