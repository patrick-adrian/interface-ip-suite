# Architecture

This document describes how the repository is organized, how a block is built
and verified, and where each interface family stops and physical-layer
hardware takes over.

## Goals

1. **Independent cores.** Every block can be built, simulated, linted, and
   documented without any unrelated block. A block depends only on what its
   manifest (`block.mk`) lists.
2. **Synthesizable RTL separate from simulation code.** RTL directories
   contain only synthesizable code. Assertions, interfaces, classes, and
   testbenches live elsewhere and attach through `bind` or the testbench top.
3. **One way of doing things.** The same layout, naming, build commands, test
   structure, and pass criteria for every family.
4. **No unverified claims.** A block is reported as verified only with
   regression and mutation-testing evidence; see
   [verification_strategy.md](verification_strategy.md).

## Directory structure

```
<family>/                       e.g. axi/, jtag/, ethernet/
  common/rtl/                   packages shared by the family (axi_pkg)
  <protocol>/                   e.g. axi4_lite/
    rtl/                        synthesizable modules
    assertions/                 block-specific SVA modules and bind files
    tb/<block>/                 testbench for one block (block.mk lives here)
    tests/<block>/              one class per test (<block>_<name>_test.svh)
    regressions/<block>.list    regression list
    docs/<block>.md             block datasheet
    README.md                   protocol overview, block index
common/                         shared by all families
  rtl/                          generic primitives (prim_*): FIFOs, synchronizers
  assertions/                   generic SVA (vr_handshake_sva)
  tb/                           ip_tb_pkg: reporting, coverage library, macros
verification/                   reusable verification IP, by protocol
  agents/<protocol>/            TB interface, transaction, driver(s), monitor
  assertions/<protocol>/        bindable protocol checkers
  coverage/<protocol>/          protocol-level functional coverage
  scoreboards/                  generic comparators (when a second user exists)
scripts/                        regression runner, coverage merge, mutation testing
reports/                        verification reports (committed); regression outputs (ignored)
build/                          all generated files (ignored)
```

### Where code goes

| Code | Location | Rule |
|---|---|---|
| Synthesizable module | `<family>/<protocol>/rtl/` | No simulation constructs; lint-clean with `-Wall` |
| Package shared by one family | `<family>/common/rtl/` | Types and constants only |
| Primitive used by several families | `common/rtl/` (`prim_` prefix) | Added when a second user appears |
| Rules of a standard protocol | `verification/assertions/<protocol>/` | Reusable on any port of that protocol |
| Rules of one block's design | `<family>/<protocol>/assertions/` | Bound to that block only |
| Driver, monitor, transaction | `verification/agents/<protocol>/` | No knowledge of any DUT |
| Reference model, scoreboard, env | `<family>/<protocol>/tb/<block>/` | Specific to one block |
| Tests | `<family>/<protocol>/tests/<block>/` | Override `body()` only |

The originally proposed `verification/common/` was folded into `common/tb/`,
so all generic testbench infrastructure has one home. Block-specific
scoreboards stay with their block; `verification/scoreboards/` is reserved
for generic comparators once two blocks need the same one.

## Dependency rules

```
common/tb, common/assertions        (no dependencies)
        ^
verification/<protocol>             (depends on common/ only)
        ^
<family>/<protocol>/tb/<block>      (depends on verification/<protocol>, common/)

<family>/common/rtl                 (no dependencies)
        ^
<family>/<protocol>/rtl             (depends on its family's common/rtl and common/rtl only)
```

- RTL never depends on simulation code.
- A family never depends on another family's RTL, except where a standard is
  layered on another (NVMe on PCIe). Such dependencies are explicit in the
  block manifest.
- Verification IP never depends on a DUT. Width-specific parameters come from
  the block's testbench configuration package.

## Build system

The top-level `Makefile` drives every block. It finds manifests at
`*/tb/<block>/block.mk`, so a new block needs no Makefile changes.

### Block manifest (`block.mk`)

| Variable | Meaning |
|---|---|
| `BLOCK_TB_TOP` | Testbench top module |
| `BLOCK_RTL_TOP` | RTL top, for lint |
| `BLOCK_DEFAULT_TEST` | Test run when only `BLOCK=` is given |
| `BLOCK_RTL` | Synthesizable sources, compile order |
| `BLOCK_TB` | Simulation sources, compile order |
| `BLOCK_INCDIRS` | Include directories for `.svh` files |
| `BLOCK_CFGS` | Named configurations; `BLOCK_CFG_<name>` lists `NAME=VALUE` defines |
| `BLOCK_LINT_PARAMS` | Parameter sets (`-G...`) for RTL lint |

Configurations are defines read by the testbench configuration package, which
derives the DUT parameters. The same test suite therefore runs against
several parameterizations without code changes.

### Flow

```
make sim TEST=<test>      TEST -> block (tests/<block>/<test>.svh) -> block.mk
                          build once per (SIM, block, CFG, WAVES, COV)
                          run with +TEST=<test> +SEED=<n> ...
```

- Build directory: `build/<sim>/<block>/<cfg>[_waves][_cov]/`; run directory
  `.../runs/<test>_s<seed>/` with `sim.log`, `func_cov.csv`, and waveforms.
- Verilator: `--binary --timing --assert`, timescale `1ns/1ps` set on the
  command line (sources contain no `` `timescale ``).
- xsim: `xvlog` → `xelab` → `xsim`, mirroring `riscv-pipelined-cpu`. Seed via
  `-sv_seed`, plusargs via `-testplusarg`.
- `make regress LIST=...` runs `scripts/run_regression.sh`, which compiles
  each configuration once and runs every listed test from that build.
- `make lint BLOCK=...` runs `verilator --lint-only -Wall` on the RTL alone,
  once per `BLOCK_LINT_PARAMS` entry.
- `make mutate BLOCK=...` builds mutated copies of the RTL from
  `tb/<block>/mutations.txt` and checks that the regression catches each.

## Clocking and reset

- One clock per synchronous domain, named `clk_i` (or `<domain>_clk_i`).
- Reset is active-low, `rst_ni`. For AXI it is asserted asynchronously and
  released synchronously, as the AXI specification requires of ARESETn.
  Reset synchronizers are the integrator's responsibility unless a block
  documents otherwise.
- Clock-domain crossings will use `common/rtl` synchronizer primitives, and
  each crossing will be documented in the block datasheet.

## PHY boundary

Ordinary RTL cannot implement analog front ends, clock-data recovery, or
multi-gigabit serializers. Each family stops at a standard digital PHY
interface or at a vendor transceiver, and documents that boundary.

| Family | RTL scope | Boundary |
|---|---|---|
| PCIe | Transaction and data-link layers; logical PHY (LTSSM) where PIPE is used | PIPE, or the vendor PCIe hard IP's user interface |
| AXI | Entire protocol | None (on-chip) |
| Ethernet | MAC: framing, FCS, flow control, statistics | MII / GMII / RGMII to an external PHY; PCS/PMA for SerDes-based rates use vendor transceivers |
| USB 2.0 | Device protocol and link logic | UTMI+ or ULPI to a USB 2.0 PHY |
| USB 3.x | Link and protocol layers | PIPE to a SuperSpeed PHY |
| HDMI | TMDS 8b/10b encode/decode, video/data island framing | 10-bit parallel symbols to I/O serializers or transceivers |
| SATA | Transport and link layers, OOB sequencing control | PIPE (SATA mode) or vendor transceivers |
| NVMe | Controller: queues, doorbells, command processing | PCIe endpoint (from the PCIe family or vendor hard IP) |
| JTAG | TAP controller, instruction/data registers, boundary-scan cells, debug access | Pins TCK/TMS/TDI/TDO/TRST*; pad cells are technology-specific |
| I2C | Master/subordinate controller, clock stretching, multi-master arbitration | Pins SCL/SDA; pad cells and pull-ups are technology-specific |
| SPI | Master/subordinate controller, modes, width, FIFO | Pins SCLK/MOSI/MISO/CSn; pad cells are technology-specific |
| UART | Baud generation, framing, FIFO | Pins TX/RX (optional RTS/CTS); electrical levels (e.g. TIA-232) out of scope |

Where an interface's spec is not public (HDMI), the block datasheet states
which publicly documented parts are implemented (for example TMDS coding from
DVI 1.0); see [protocol_references.md](protocol_references.md).

### M.2 and NVMe

M.2 is a card and connector form factor (PCI-SIG M.2 specification). An M.2
socket carries PCIe lanes, SATA, USB, or other signals depending on its key.
NVMe is a storage protocol that runs over PCIe (and other transports). An "M.2
NVMe drive" is therefore an NVMe controller behind a PCIe endpoint on an M.2
card. The suite implements NVMe controller logic on top of a PCIe endpoint.
There is no M.2 RTL, because a form factor has no logic.

## Verification architecture

See [verification_strategy.md](verification_strategy.md). In short, each
testbench is a class-based environment with a factory (`+TEST=`), a driver
and monitor from `verification/agents`, and a scoreboard with a reference
model written from the block specification. It also has bound protocol and
block assertions, and functional coverage. Tests pass only when they print
`TEST PASSED`, exit with status 0, and log no errors.
