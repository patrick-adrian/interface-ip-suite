//==============================================================================
//  Package:      pcie_tlp_rx_tb_cfg_pkg
//  File:         pcie_tlp_rx_tb_cfg_pkg.sv
//  Description:  DUT configuration under test, shared by the testbench top
//                (DUT parameters) and the reference model. Override with
//                defines (see CFG in block.mk).
//==============================================================================

`ifndef PCIE_RX_DATA_W
  `define PCIE_RX_DATA_W 64
`endif
`ifndef PCIE_RX_CHECK_OPT
  `define PCIE_RX_CHECK_OPT 1
`endif

package pcie_tlp_rx_tb_cfg_pkg;

    localparam int unsigned DATA_W         = `PCIE_RX_DATA_W;
    localparam int unsigned N              = DATA_W / 32;
    localparam bit          CHECK_OPTIONAL = `PCIE_RX_CHECK_OPT;

endpackage
