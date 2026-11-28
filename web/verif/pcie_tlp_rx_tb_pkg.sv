//==============================================================================
//  Package:      pcie_tlp_rx_tb_pkg
//  File:         pcie_tlp_rx_tb_pkg.sv
//  Description:  pcie_tlp_rx verification environment and tests.
//==============================================================================

`include "ip_tb_macros.svh"

package pcie_tlp_rx_tb_pkg;

    import ip_tb_pkg::*;
    import pcie_tlp_vip_pkg::*;
    import pcie_tlp_rx_tb_cfg_pkg::*;
    import pcie_pkg::tlp_kind_e;
    import pcie_pkg::tlp_err_e;

    // Environment
    `include "pcie_tlp_rx_out.svh"
    `include "pcie_tlp_rx_out_monitor.svh"
    `include "pcie_tlp_rx_sink.svh"
    `include "pcie_tlp_rx_model.svh"
    `include "pcie_tlp_rx_cov.svh"
    `include "pcie_tlp_rx_scoreboard.svh"
    `include "pcie_tlp_rx_env.svh"
    `include "pcie_tlp_rx_base_test.svh"

    // Tests (tests/pcie_tlp_rx/)
    `include "pcie_tlp_rx_smoke_test.svh"
    `include "pcie_tlp_rx_kinds_test.svh"
    `include "pcie_tlp_rx_align_test.svh"
    `include "pcie_tlp_rx_malformed_test.svh"
    `include "pcie_tlp_rx_optional_test.svh"
    `include "pcie_tlp_rx_mps_test.svh"
    `include "pcie_tlp_rx_backpressure_test.svh"
    `include "pcie_tlp_rx_throughput_test.svh"
    `include "pcie_tlp_rx_reset_test.svh"
    `include "pcie_tlp_rx_random_test.svh"

    `include "pcie_tlp_rx_test_factory.svh"

endpackage
