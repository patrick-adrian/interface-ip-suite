//==============================================================================
//  Module:       tb_pcie_tlp_rx
//  File:         tb_pcie_tlp_rx.sv
//  Description:  Testbench top for pcie_tlp_rx. Instantiates the DUT, the
//                input stream and output interfaces, and runs the test
//                selected with +TEST=<name>. Assertions are attached by
//                pcie_tlp_rx_bind.sv.
//==============================================================================

module tb_pcie_tlp_rx;

    import ip_tb_pkg::*;
    import pcie_tlp_rx_tb_cfg_pkg::*;
    import pcie_tlp_rx_tb_pkg::*;

    logic clk = 1'b0;
    always #5 clk = ~clk;   // 100 MHz

    pcie_tlp_tb_if     tlp (clk);
    pcie_tlp_rx_out_if out (clk);

    logic [DATA_W-1:0]   m_tdata;
    logic [N-1:0]        m_tkeep;
    pcie_pkg::tlp_kind_e m_kind;
    pcie_pkg::tlp_err_e  m_err;

    pcie_tlp_rx #(
        .DATA_W         (DATA_W),
        .CHECK_OPTIONAL (CHECK_OPTIONAL)
    ) u_dut (
        .clk_i             (clk),
        .rst_ni            (tlp.rst_n),
        .cfg_max_payload_i (out.max_payload),
        .s_tlp_tvalid      (tlp.tvalid),
        .s_tlp_tready      (tlp.tready),
        .s_tlp_tdata       (tlp.tdata[DATA_W-1:0]),
        .s_tlp_tkeep       (tlp.tkeep[N-1:0]),
        .s_tlp_tlast       (tlp.tlast),
        .m_tlp_tvalid      (out.tvalid),
        .m_tlp_tready      (out.tready),
        .m_tlp_tdata       (m_tdata),
        .m_tlp_tkeep       (m_tkeep),
        .m_tlp_tlast       (out.tlast),
        .m_tlp_hdr         (out.hdr),
        .m_tlp_kind        (m_kind),
        .m_tlp_err         (m_err)
    );

    assign out.rst_n = tlp.rst_n;
    assign out.tdata = 256'(m_tdata);
    assign out.tkeep = 8'(m_tkeep);
    assign out.kind  = m_kind;
    assign out.err   = m_err;

`ifdef IP_WAVES
    initial begin
        string wave_file;
        if (!$value$plusargs("WAVES_FILE=%s", wave_file)) wave_file = "waves.fst";
        $dumpfile(wave_file);
        $dumpvars(0, tb_pcie_tlp_rx);
    end
`endif

    initial begin
        string                test_name;
        pcie_tlp_rx_env       env;
        pcie_tlp_rx_base_test test;

        // Power-on reset: a real falling edge before the first clock edge, so
        // asynchronous resets fire even in 2-state simulation where the
        // initial value of rst_n may already be 0.
        tlp.rst_n = 1'b1;
        #1 tlp.rst_n = 1'b0;

        ip_report::configure();
        if (!$value$plusargs("TEST=%s", test_name)) test_name = "pcie_tlp_rx_smoke_test";

        env = new(tlp, out);
        env.init_signals();
        test = create_test(test_name, env);
        if (test == null) ip_report::fatal("TB", $sformatf("unknown test '%s'", test_name));

        test.run();
        $finish;
    end

endmodule
