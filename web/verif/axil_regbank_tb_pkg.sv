//==============================================================================
//  Package:      axil_regbank_tb_pkg
//  File:         axil_regbank_tb_pkg.sv
//  Description:  axil_regbank verification environment and tests.
//==============================================================================

`include "ip_tb_macros.svh"

package axil_regbank_tb_pkg;

    import ip_tb_pkg::*;
    import axil_vip_pkg::*;
    import axil_regbank_tb_cfg_pkg::*;

    // Environment
    `include "axil_regbank_model.svh"
    `include "axil_regbank_cov.svh"
    `include "axil_regbank_scoreboard.svh"
    `include "axil_regbank_env.svh"
    `include "axil_regbank_base_test.svh"

    // Tests (tests/axil_regbank/)
    `include "axil_regbank_smoke_test.svh"
    `include "axil_regbank_reset_test.svh"
    `include "axil_regbank_strobe_test.svh"
    `include "axil_regbank_access_test.svh"
    `include "axil_regbank_decode_test.svh"
    `include "axil_regbank_aw_w_skew_test.svh"
    `include "axil_regbank_backpressure_test.svh"
    `include "axil_regbank_throughput_test.svh"
    `include "axil_regbank_random_test.svh"

    `include "axil_regbank_test_factory.svh"

endpackage
