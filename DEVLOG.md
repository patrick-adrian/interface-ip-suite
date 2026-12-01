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

## 2026-12-01

Obtained PCIe Base Specification Revision 6.0 (7.0 not found); kept locally
under `docs/specs/` (git-ignored). Re-pinned PCIe to 6.0 Non-Flit Mode and
checked `pcie_tlp_rx` against it. Fixed: byte enables were checked where TH
makes them a Steering Tag (legal TLPs flagged Malformed); DMWr now decodes;
AT no longer checked on I/O and Configuration Requests. Regression 37/37,
mutation 26/26; report in `reports/pcie_tlp_rx.md`. Next: `pcie_tlp_tx`.
