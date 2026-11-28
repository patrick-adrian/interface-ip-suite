//==============================================================================
//  File:         ip_tb_macros.svh
//  Description:  Macros shared by every testbench (simulation only).
//
//  IP_WAIT_CLK(vif)
//    Advances a class-based testbench process to the next sampling edge of
//    an interface that has a clocking block named `cb` and a clock `clk`.
//    After it returns, read DUT outputs as vif.cb.<signal> (pre-edge values)
//    and drive with nonblocking assignments, vif.<signal> <= value.
//
//    Standard simulators use @(vif.cb), whose ordering against clockvar
//    updates the LRM defines. Verilator 5.042 drops @(cb) events when the
//    resumed process issues nonblocking drives, so on Verilator the macro
//    waits on the raw edge instead; clockvars are already updated when the
//    process resumes (checked with a dedicated probe, see
//    docs/verification_strategy.md, "Simulator constraints").
//==============================================================================

`ifndef IP_TB_MACROS_SVH
`define IP_TB_MACROS_SVH

`ifdef VERILATOR
  `define IP_WAIT_CLK(vif) @(posedge vif.clk)
`else
  `define IP_WAIT_CLK(vif) @(vif.cb)
`endif

`endif
