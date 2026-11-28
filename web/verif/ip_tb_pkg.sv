//==============================================================================
//  Package:      ip_tb_pkg
//  File:         ip_tb_pkg.sv
//  Description:  Protocol-agnostic testbench infrastructure shared by every
//                IP verification environment (simulation only):
//                  - ip_report:  logging, check/error accounting, PASS/FAIL
//                  - ip_coverpoint / ip_covergroup: portable functional
//                    coverage (Verilator 5.042 ignores native covergroups)
//==============================================================================

`include "ip_tb_macros.svh"

package ip_tb_pkg;

    `include "ip_report.svh"
    `include "ip_coverage.svh"

endpackage
