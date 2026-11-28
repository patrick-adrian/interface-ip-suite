//==============================================================================
//  Module:       tb_axil_regbank
//  File:         tb_axil_regbank.sv
//  Description:  Testbench top for axil_regbank. Instantiates the DUT, the
//                AXI4-Lite and hardware-side interfaces, and runs the test
//                selected with +TEST=<name>. Assertions are attached by
//                axil_regbank_bind.sv.
//==============================================================================

module tb_axil_regbank;

    import ip_tb_pkg::*;
    import axil_regbank_tb_cfg_pkg::*;
    import axil_regbank_tb_pkg::*;

    logic clk = 1'b0;
    always #5 clk = ~clk;   // 100 MHz

    axil_tb_if         axil (clk);
    axil_regbank_hw_if hw   (clk);

    logic [DATA_W-1:0] rdata;

    axil_regbank #(
        .ADDR_W     (ADDR_W),
        .DATA_W     (DATA_W),
        .NUM_REGS   (NUM_REGS),
        .RESET_VAL  (RESET_VAL),
        .WRITE_MASK (WRITE_MASK)
    ) u_dut (
        .clk_i          (clk),
        .rst_ni         (axil.rst_n),
        .s_axil_awvalid (axil.awvalid),
        .s_axil_awready (axil.awready),
        .s_axil_awaddr  (axil.awaddr[ADDR_W-1:0]),
        .s_axil_awprot  (axil.awprot),
        .s_axil_wvalid  (axil.wvalid),
        .s_axil_wready  (axil.wready),
        .s_axil_wdata   (axil.wdata[DATA_W-1:0]),
        .s_axil_wstrb   (axil.wstrb[DATA_BYTES-1:0]),
        .s_axil_bvalid  (axil.bvalid),
        .s_axil_bready  (axil.bready),
        .s_axil_bresp   (axil.bresp),
        .s_axil_arvalid (axil.arvalid),
        .s_axil_arready (axil.arready),
        .s_axil_araddr  (axil.araddr[ADDR_W-1:0]),
        .s_axil_arprot  (axil.arprot),
        .s_axil_rvalid  (axil.rvalid),
        .s_axil_rready  (axil.rready),
        .s_axil_rdata   (rdata),
        .s_axil_rresp   (axil.rresp),
        .reg_q_o        (hw.reg_q),
        .reg_hw_i       (hw.reg_hw),
        .reg_wr_o       (hw.reg_wr),
        .reg_rd_o       (hw.reg_rd)
    );

    assign axil.rdata = 64'(rdata);

`ifdef IP_WAVES
    initial begin
        string wave_file;
        if (!$value$plusargs("WAVES_FILE=%s", wave_file)) wave_file = "waves.fst";
        $dumpfile(wave_file);
        $dumpvars(0, tb_axil_regbank);
    end
`endif

    initial begin
        string                 test_name;
        axil_regbank_env       env;
        axil_regbank_base_test test;

        // Power-on reset: a real falling edge before the first clock edge, so
        // asynchronous resets fire even in 2-state simulation where the
        // initial value of rst_n may already be 0.
        axil.rst_n = 1'b1;
        hw.reg_hw  = '0;
        #1 axil.rst_n = 1'b0;

        ip_report::configure();
        if (!$value$plusargs("TEST=%s", test_name)) test_name = "axil_regbank_smoke_test";

        env = new(axil, hw);
        env.drv.init_signals();
        test = create_test(test_name, env);
        if (test == null) ip_report::fatal("TB", $sformatf("unknown test '%s'", test_name));

        test.run();
        $finish;
    end

endmodule
