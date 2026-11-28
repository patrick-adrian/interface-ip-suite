# ==============================================================================
#  Block manifest: axil_regbank
#  Read by the top-level Makefile. All paths are relative to the repository
#  root. See docs/architecture.md ("Build system").
# ==============================================================================

AXIL_RB_TB := axi/axi4_lite/tb/axil_regbank

BLOCK_TB_TOP       := tb_axil_regbank
BLOCK_RTL_TOP      := axil_regbank
BLOCK_DEFAULT_TEST := axil_regbank_smoke_test

# Synthesizable RTL, in compile order.
BLOCK_RTL := \
    axi/common/rtl/axi_pkg.sv \
    axi/axi4_lite/rtl/axil_regbank.sv

# Simulation-only sources, in compile order.
BLOCK_TB := \
    common/tb/ip_tb_pkg.sv \
    common/assertions/vr_handshake_sva.sv \
    verification/assertions/axi4_lite/axil_protocol_checker.sv \
    verification/agents/axi4_lite/axil_tb_if.sv \
    verification/agents/axi4_lite/axil_vip_pkg.sv \
    axi/axi4_lite/assertions/axil_regbank_sva.sv \
    axi/axi4_lite/assertions/axil_regbank_bind.sv \
    $(AXIL_RB_TB)/axil_regbank_tb_cfg_pkg.sv \
    $(AXIL_RB_TB)/axil_regbank_hw_if.sv \
    $(AXIL_RB_TB)/axil_regbank_tb_pkg.sv \
    $(AXIL_RB_TB)/tb_axil_regbank.sv

BLOCK_INCDIRS := \
    common/tb \
    verification/agents/axi4_lite \
    verification/coverage/axi4_lite \
    $(AXIL_RB_TB) \
    axi/axi4_lite/tests/axil_regbank

# Configurations (select with CFG=<name>). Each is a list of NAME=VALUE
# defines applied to the testbench, which derives the DUT parameters.
BLOCK_CFGS := default dw64 small

BLOCK_CFG_default :=
BLOCK_CFG_dw64    := AXIL_RB_DATA_W=64 AXIL_RB_ADDR_W=9
BLOCK_CFG_small   := AXIL_RB_NUM_REGS=5 AXIL_RB_ADDR_W=5

# RTL lint runs once per parameter set (verilator -G overrides).
BLOCK_LINT_PARAMS := \
    "" \
    "-GDATA_W=64" \
    "-GNUM_REGS=5" \
    "-GNUM_REGS=1 -GADDR_W=3" \
    "-GNUM_REGS=16 -GADDR_W=6" \
    "-GNUM_REGS=5 -GDATA_W=64 -GADDR_W=40"
