#!/usr/bin/env bash
# Refresh catalog copies of RTL, verification, and reports.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WEB="$ROOT/web"

mkdir -p "$WEB/rtl" "$WEB/verif" "$WEB/reports"

# RTL + SVA
cp "$ROOT/axi/axi4_lite/rtl/axil_regbank.sv" "$WEB/rtl/"
cp "$ROOT/axi/common/rtl/axi_pkg.sv" "$WEB/rtl/"
cp "$ROOT/axi/axi4_lite/assertions/axil_regbank_sva.sv" "$WEB/rtl/"
cp "$ROOT/axi/axi4_lite/assertions/axil_regbank_bind.sv" "$WEB/rtl/"
cp "$ROOT/verification/assertions/axi4_lite/axil_protocol_checker.sv" "$WEB/rtl/"

# Shared TB library
cp "$ROOT/common/tb/ip_tb_pkg.sv" "$WEB/verif/"
cp "$ROOT/common/tb/ip_report.svh" "$WEB/verif/"
cp "$ROOT/common/tb/ip_coverage.svh" "$WEB/verif/"
cp "$ROOT/common/tb/ip_tb_macros.svh" "$WEB/verif/"

# AXI4-Lite VIP
cp "$ROOT/verification/agents/axi4_lite/axil_vip_pkg.sv" "$WEB/verif/"
cp "$ROOT/verification/agents/axi4_lite/axil_tb_if.sv" "$WEB/verif/"
cp "$ROOT/verification/agents/axi4_lite/axil_txn.svh" "$WEB/verif/"
cp "$ROOT/verification/agents/axi4_lite/axil_cfg.svh" "$WEB/verif/"
cp "$ROOT/verification/agents/axi4_lite/axil_master_driver.svh" "$WEB/verif/"
cp "$ROOT/verification/agents/axi4_lite/axil_monitor.svh" "$WEB/verif/"
cp "$ROOT/verification/coverage/axi4_lite/axil_protocol_cov.svh" "$WEB/verif/"

# Block TB
cp "$ROOT/axi/axi4_lite/tb/axil_regbank/"*.sv "$WEB/verif/"
cp "$ROOT/axi/axi4_lite/tb/axil_regbank/"*.svh "$WEB/verif/"

# Directed + random tests
cp "$ROOT/axi/axi4_lite/tests/axil_regbank/"*.svh "$WEB/verif/"

# PCIe: RTL + SVA
cp "$ROOT/pcie/common/rtl/pcie_pkg.sv" "$WEB/rtl/"
cp "$ROOT/pcie/transaction/rtl/pcie_tlp_rx.sv" "$WEB/rtl/"
cp "$ROOT/pcie/transaction/assertions/pcie_tlp_rx_sva.sv" "$WEB/rtl/"
cp "$ROOT/pcie/transaction/assertions/pcie_tlp_rx_bind.sv" "$WEB/rtl/"
cp "$ROOT/verification/assertions/pcie_tlp/pcie_tlp_stream_checker.sv" "$WEB/rtl/"

# PCIe TLP VIP
cp "$ROOT/verification/agents/pcie_tlp/"*.sv "$WEB/verif/"
cp "$ROOT/verification/agents/pcie_tlp/"*.svh "$WEB/verif/"
cp "$ROOT/verification/coverage/pcie_tlp/pcie_tlp_cov.svh" "$WEB/verif/"

# PCIe block TB and tests
cp "$ROOT/pcie/transaction/tb/pcie_tlp_rx/"*.sv "$WEB/verif/"
cp "$ROOT/pcie/transaction/tb/pcie_tlp_rx/"*.svh "$WEB/verif/"
cp "$ROOT/pcie/transaction/tests/pcie_tlp_rx/"*.svh "$WEB/verif/"

# Reports
cp "$ROOT/reports/axil_regbank.md" "$WEB/reports/"
cp "$ROOT/reports/pcie_tlp_rx.md" "$WEB/reports/"

echo "Catalog sources refreshed."
