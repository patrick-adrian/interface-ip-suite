# Roadmap

Work proceeds one milestone at a time. Each milestone ends with code that
compiles, a passing regression, mutation testing, and updated documentation.
Status changes only with recorded evidence ([verification_strategy.md](verification_strategy.md)).

## Phase 0: Foundation

| Item | Status |
|---|---|
| Repository structure, README, license, contributing guide | Done |
| Architecture, coding standards, verification strategy, protocol references | Done |
| Makefile: block discovery, Verilator flow, configurations, lint, waves, coverage | Done, exercised |
| Makefile: xsim flow (xvlog/xelab/xsim) | Written, **not run** (Vivado not installed) |
| Regression runner, coverage merge, SVA cover report, mutation runner, tool check | Done, exercised |
| Testbench infrastructure: `ip_report`, coverage library, timing macro, handshake SVA | Done |
| Synthesis check flow (Vivado, or Yosys with the slang frontend) | Open: the native Yosys frontend cannot parse the SystemVerilog used here |
| Continuous integration | Open |

## Phase 1: AXI

Order fixed by dependency: each block's verification IP is reused by the
next. Details in [../axi/README.md](../axi/README.md).

| Milestone | Deliverable | Status |
|---|---|---|
| 1.1 | `axil_regbank`: AXI4-Lite subordinate register bank | **Verified (Verilator)**: [report](../reports/axil_regbank.md) |
| 1.2 | AXI4-Lite manager: command interface to AXI4-Lite, outstanding transactions | **Paused** (not started; PCIe Phase 5 taken first) |
| 1.3 | AXI4-Lite interconnect: 1:N decoder, N:1 arbiter, M×N crossbar | Planned |
| 1.4 | AXI4 subordinate (memory), single-beat, with IDs | Planned |
| 1.5 | AXI4 bursts: INCR, WRAP, FIXED; narrow and unaligned transfers; 4 KB rule | Planned |
| 1.6 | AXI4 interconnect: arbitration, ID handling, ordering | Planned |
| 1.7 | AXI4-Stream: register slice, FIFO, width converter, mux/broadcast | Planned |

## Phase 5: PCIe (started ahead of Phases 2 to 4)

Taken before JTAG, Ethernet, and USB at the project owner's request; Phase 1
resumes at Milestone 1.2. Specification: PCIe Base Specification Revision
3.0, **not obtained** (see [protocol_references.md](protocol_references.md)).
PHY boundary, TLP stream format, and details: [../pcie/README.md](../pcie/README.md).

| Milestone | Deliverable | Status |
|---|---|---|
| 5.1 | `pcie_tlp_rx`: receive TLP parser, Malformed TLP checks, payload realignment | **Verified (Verilator)**: [report](../reports/pcie_tlp_rx.md) |
| 5.2 | `pcie_tlp_tx`: TLP formatter | Next |
| 5.3 | Completer: request decode to a local bus, Completion generation | Planned |
| 5.4 | Configuration space: Type 0 header, PCI Express Capability | Planned |

## Later phases

Each later phase starts by pinning its specifications
([protocol_references.md](protocol_references.md)) and writing its PHY
boundary into the family README. Catalog presentation order is PCIe, AXI,
Ethernet, USB, HDMI, storage, JTAG, I2C, SPI, UART (phase numbers below are
historical and do not force build order).

| Phase | Family | First milestone |
|---|---|---|
| 3 | Ethernet MAC | MAC TX/RX with FCS over GMII, AXI4-Stream user side |
| 4 | USB 2.0, then 3.x | USB 2.0 device protocol engine over UTMI+ |
| 7 | HDMI TX/RX | TMDS encoder/decoder (DVI 1.0) and video timing |
| 6 | Storage: SATA, NVMe | NVMe controller register and queue logic over a PCIe endpoint interface |
| 2 | JTAG / boundary scan / debug access | IEEE 1149.1 TAP controller with IDCODE, BYPASS, boundary-scan register |
| 8 | I2C | Master/subordinate controller with clock stretching |
| 9 | SPI | Master/subordinate controller with configurable mode and FIFO |
| 10 | UART | Asynchronous serial with configurable baud, framing, and FIFO |
| 11 | Future: APB, Wishbone, DMA, DDR controller (to DFI), cache interfaces | Scheduled as needed; APB and DMA are useful early |
