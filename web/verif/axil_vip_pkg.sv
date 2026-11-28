//==============================================================================
//  Package:      axil_vip_pkg
//  File:         axil_vip_pkg.sv
//  Description:  Reusable AXI4-Lite verification IP (simulation only).
//                  axil_cfg            agent configuration and timing knobs
//                  axil_txn            transaction (stimulus and observation)
//                  axil_master_driver  active manager-side driver
//                  axil_monitor        passive monitor
//                  axil_protocol_cov   protocol-level functional coverage
//==============================================================================

`include "ip_tb_macros.svh"

package axil_vip_pkg;

    import ip_tb_pkg::*;

    typedef enum bit {
        AXIL_READ  = 1'b0,
        AXIL_WRITE = 1'b1
    } axil_kind_e;

    localparam logic [1:0] AXIL_OKAY   = 2'b00;
    localparam logic [1:0] AXIL_EXOKAY = 2'b01;
    localparam logic [1:0] AXIL_SLVERR = 2'b10;
    localparam logic [1:0] AXIL_DECERR = 2'b11;

    function automatic string axil_resp_name(logic [1:0] resp);
        case (resp)
            AXIL_OKAY:   return "OKAY";
            AXIL_EXOKAY: return "EXOKAY";
            AXIL_SLVERR: return "SLVERR";
            default:     return "DECERR";
        endcase
    endfunction

    `include "axil_cfg.svh"
    `include "axil_txn.svh"
    `include "axil_master_driver.svh"
    `include "axil_monitor.svh"
    `include "axil_protocol_cov.svh"

endpackage
