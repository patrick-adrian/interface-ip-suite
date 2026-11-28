# Dev log

## 2026-11-28

Phase 0 landed: repo layout, docs, Makefile (Verilator + untested xsim),
regression/coverage/mutation tooling, and shared TB infrastructure.

AXI Milestone 1.1: `axil_regbank` verified in Verilator (regression + mutation);
report in `reports/axil_regbank.md`. Milestone 1.2 (AXI4-Lite manager) paused
so PCIe can go first.

PCIe Phase 5 started; Milestone 5.1: `pcie_tlp_rx` (TLP decode, Malformed TLP
checks, payload realignment) verified in Verilator; report in
`reports/pcie_tlp_rx.md`. Spec doc still not obtained. Next: `pcie_tlp_tx`.

Static catalog site under `web/`: block pages with source and reports, handshake
and dataflow animations, `axil_regbank` IP boundary labeling; catalog updated
for `pcie_tlp_rx` and the paused AXI manager.
