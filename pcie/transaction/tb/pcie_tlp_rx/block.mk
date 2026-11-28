# ==============================================================================
#  Block manifest: pcie_tlp_rx
#  Read by the top-level Makefile. All paths are relative to the repository
#  root. See docs/architecture.md ("Build system").
# ==============================================================================

PCIE_RX_TB := pcie/transaction/tb/pcie_tlp_rx

BLOCK_TB_TOP       := tb_pcie_tlp_rx
BLOCK_RTL_TOP      := pcie_tlp_rx
BLOCK_DEFAULT_TEST := pcie_tlp_rx_smoke_test

# Synthesizable RTL, in compile order.
BLOCK_RTL := \
    pcie/common/rtl/pcie_pkg.sv \
    pcie/transaction/rtl/pcie_tlp_rx.sv

# Simulation-only sources, in compile order.
BLOCK_TB := \
    common/tb/ip_tb_pkg.sv \
    common/assertions/vr_handshake_sva.sv \
    verification/assertions/pcie_tlp/pcie_tlp_stream_checker.sv \
    verification/agents/pcie_tlp/pcie_tlp_tb_if.sv \
    verification/agents/pcie_tlp/pcie_tlp_vip_pkg.sv \
    pcie/transaction/assertions/pcie_tlp_rx_sva.sv \
    pcie/transaction/assertions/pcie_tlp_rx_bind.sv \
    $(PCIE_RX_TB)/pcie_tlp_rx_tb_cfg_pkg.sv \
    $(PCIE_RX_TB)/pcie_tlp_rx_out_if.sv \
    $(PCIE_RX_TB)/pcie_tlp_rx_tb_pkg.sv \
    $(PCIE_RX_TB)/tb_pcie_tlp_rx.sv

BLOCK_INCDIRS := \
    common/tb \
    verification/agents/pcie_tlp \
    verification/coverage/pcie_tlp \
    $(PCIE_RX_TB) \
    pcie/transaction/tests/pcie_tlp_rx

# Configurations (select with CFG=<name>). Each is a list of NAME=VALUE
# defines applied to the testbench, which derives the DUT parameters.
BLOCK_CFGS := default dw128 dw256 nochk

BLOCK_CFG_default :=
BLOCK_CFG_dw128   := PCIE_RX_DATA_W=128
BLOCK_CFG_dw256   := PCIE_RX_DATA_W=256
BLOCK_CFG_nochk   := PCIE_RX_CHECK_OPT=0

# RTL lint runs once per parameter set (verilator -G overrides).
BLOCK_LINT_PARAMS := \
    "" \
    "-GDATA_W=128" \
    "-GDATA_W=256" \
    "-GCHECK_OPTIONAL=0" \
    "-GDATA_W=256 -GCHECK_OPTIONAL=0"
