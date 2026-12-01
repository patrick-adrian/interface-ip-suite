# Interface IP Suite

Synthesizable SystemVerilog (IEEE 1800-2017) interface IP with class-based,
self-checking verification. Each core is built, tested, and documented on its
own; cores share only small, generic packages.

The suite is developed incrementally. **AXI was the first family, not the whole
project**, and PCIe is now under way; see [docs/roadmap.md](docs/roadmap.md).

## Status

Only blocks with simulation evidence are listed as verified. "Verified" means
the block's regression passes and the tests catch every injected bug in its
mutation list (see [docs/verification_strategy.md](docs/verification_strategy.md)).

| Block | Family | Description | Status |
|---|---|---|---|
| `axil_regbank` | AXI4-Lite | Subordinate with `NUM_REGS` registers, per-bit RW/RO | Verified in Verilator (see [report](reports/axil_regbank.md)) |
| `pcie_tlp_rx` | PCIe | Receive TLP parser: decode, Malformed TLP checks, payload realignment | Verified in Verilator (see [report](reports/pcie_tlp_rx.md)) against PCIe Base Specification 6.0, Non-Flit Mode |
| `pcie_tlp_tx` | PCIe | TLP formatter | Planned, next |
| AXI4-Lite manager, interconnect | AXI4-Lite | | Paused (manager was next) |
| AXI4, AXI4-Stream | AXI | | Planned |
| Ethernet MAC, USB, HDMI, SATA/NVMe, JTAG, I2C, SPI, UART | | | Planned, see roadmap |

Not yet done anywhere: synthesis checks (no Vivado or slang-capable Yosys on
the development machine yet), Vivado simulator (xsim) runs (the flow is in the
Makefile but has not been executed), and formal verification.

## Quick start

Requirements: Verilator 5.x (5.042 tested), Z3 (Verilator's solver for
`randomize()`), Python 3, GNU Make. On macOS: `brew install verilator z3`.

```bash
make check-tools                                   # what is installed
make sim TEST=axil_regbank_smoke_test              # build + run one test
make sim TEST=axil_regbank_random_test SEED=7 CFG=dw64 WAVES=1
make waves TEST=axil_regbank_random_test SEED=7 CFG=dw64 WAVES=1
make regress LIST=axi/axi4_lite/regressions/axil_regbank.list
make sim TEST=pcie_tlp_rx_random_test CFG=dw256    # PCIe TLP parser, 256-bit stream
make regress-all                                   # every regression list
make lint-all                                      # verilator -Wall on all RTL
make mutate BLOCK=axil_regbank                     # do the tests catch injected bugs?
make help
```

`SIM=xsim` selects the Vivado simulator (xvlog, xelab, xsim), following the
flow of the `riscv-pipelined-cpu` project. It is untested so far.

## Repository layout

```
docs/                     architecture, standards, verification, references, roadmap
common/
  rtl/                    generic synthesizable primitives (prim_*)      [empty so far]
  assertions/             generic SVA (valid/ready handshake)
  tb/                     reporting, coverage library, TB macros
axi/
  common/rtl/             axi_pkg (response and protection encodings)
  axi4_lite/              rtl/ assertions/ tb/ tests/ regressions/ docs/
  axi4/  axi4_stream/     planned
pcie/
  common/rtl/             pcie_pkg (TLP header layouts, encodings, kinds, error codes)
  transaction/            rtl/ assertions/ tb/ tests/ regressions/ docs/
verification/
  agents/<protocol>/      reusable drivers, monitors, transactions, TB interfaces
  assertions/<protocol>/  reusable protocol checkers (bindable)
  coverage/<protocol>/    reusable protocol coverage
  scoreboards/            generic comparators                            [empty so far]
ethernet/ usb/ hdmi/ sata/ nvme/ jtag/   planned families (README only)
i2c/ spi/ uart/                          planned families (README only)
scripts/                  regression, coverage merge, mutation testing, tool check
reports/                  verification reports; regression outputs (git-ignored)
web/                      static catalog site
```

Every IP family follows the same internal layout; see
[docs/architecture.md](docs/architecture.md).

## Interface taxonomy

The suite distinguishes physical interfaces, protocols, and form factors.
Only digital protocol logic is implemented in RTL; each family documents
where it stops and a PHY, transceiver, or SerDes takes over.

Order matches the catalog site: PCIe, AXI, Ethernet, USB, HDMI, storage,
JTAG, I2C, SPI, UART.

| Name | Kind | In this suite |
|---|---|---|
| PCIe | Layered protocol over SerDes | Transaction/data-link layers to PIPE or vendor hard IP |
| AXI4, AXI4-Lite, AXI4-Stream | On-chip bus protocols | Full implementation |
| Ethernet | MAC (protocol) over a PHY | MAC to a MII/GMII/RGMII-class PHY interface |
| USB 2.0 / 3.x | Protocol over a PHY | Link/protocol layers to UTMI+/ULPI or PIPE |
| HDMI | Video link (TMDS) | TMDS encode/decode, framing; serialization by I/O SerDes |
| SATA | Layered protocol over SerDes | Link/transport layers to PIPE or vendor transceivers |
| NVMe | Protocol carried over PCIe | Controller logic on top of a PCIe endpoint |
| M.2 | Form factor (connector and card) | Not RTL; noted for NVMe/SATA context only |
| JTAG (IEEE 1149.1) | Test access port + protocol | TAP controller, boundary scan, debug access |
| I2C | Two-wire serial bus | Master/subordinate controller |
| SPI | Synchronous serial bus | Master/subordinate controller |
| UART | Asynchronous serial | Configurable baud, framing, FIFO |

## Catalog site

```bash
cd web && python3 -m http.server 8080
```

## Documentation

- [docs/architecture.md](docs/architecture.md): structure, layering, build system, PHY boundary
- [docs/coding_standards.md](docs/coding_standards.md): naming, clocks/resets, RTL and TB rules
- [docs/verification_strategy.md](docs/verification_strategy.md): methodology, pass criteria, simulator notes
- [docs/protocol_references.md](docs/protocol_references.md): specifications and revisions
- [docs/roadmap.md](docs/roadmap.md): phases and milestones
- [CONTRIBUTING.md](CONTRIBUTING.md): adding a block, definition of done

## License

MIT; see [LICENSE](LICENSE).
