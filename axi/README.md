# AXI Family

AMBA AXI4, AXI4-Lite, and AXI4-Stream cores, built against ARM IHI 0022
Issue H.c and IHI 0051 (see [../docs/protocol_references.md](../docs/protocol_references.md)).

```
axi/
  common/rtl/axi_pkg.sv      response and protection encodings
  axi4_lite/                 AXI4-Lite blocks           (README.md)
  axi4/                      AXI4 blocks                (planned)
  axi4_stream/               AXI4-Stream blocks         (planned)
```

## Blocks

| Block | Protocol | Role | Status |
|---|---|---|---|
| [`axil_regbank`](axi4_lite/docs/axil_regbank.md) | AXI4-Lite | Subordinate: register bank | Verified (Verilator) |
| `axil_manager` (name to confirm) | AXI4-Lite | Manager: simple request/response port to AXI4-Lite | Milestone 1.2, paused (PCIe taken first) |
| `axil_demux`, `axil_mux`, `axil_xbar` | AXI4-Lite | Interconnect | Milestone 1.3 |
| `axi_ram` | AXI4 | Subordinate: memory with IDs, then bursts | Milestones 1.4, 1.5 |
| `axi_demux`, `axi_mux`, `axi_xbar` | AXI4 | Interconnect with ID-based ordering | Milestone 1.6 |
| `axis_register`, `axis_fifo`, `axis_width_conv`, `axis_mux` | AXI4-Stream | Stream utilities | Milestone 1.7 |

## Architecture decisions

- **Flat ports** named after the spec signals (`s_axil_awvalid`,
  `m_axi_arlen`). Interfaces are used only in testbenches.
- **Parameters**: `ADDR_W`, `DATA_W` (AXI4-Lite: 32 or 64, checked at
  elaboration), `ID_W` and `USER_W` for AXI4. The parameter set of each block
  is listed in its datasheet.
- **No combinational input-to-output paths** on AXI ports: READY is derived
  from local state, or the block documents a registered-path exception.
- **Clock and reset**: one `clk_i`, active-low `rst_ni`, asynchronous assert
  and synchronous release (ARESETn rules).
- **Primitives** shared with other families (skid buffer, FIFO, round-robin
  arbiter) go in `common/rtl/` with the `prim_` prefix when the first AXI
  block needs them (expected at Milestone 1.3).

## Verification IP

Reusable pieces live in `verification/` and grow with the milestones.

| Component | Exists | Added at |
|---|---|---|
| `axil_tb_if`, `axil_txn`, `axil_cfg` | yes | 1.1 |
| `axil_master_driver` (drives a subordinate) | yes | 1.1 |
| `axil_monitor` (passive) | yes | 1.1 |
| `axil_protocol_checker` (bindable SVA) | yes | 1.1 |
| `axil_protocol_cov` | yes | 1.1 |
| AXI4-Lite subordinate responder with memory model (drives a manager) | no | 1.2 |
| AXI4 TB interface, transaction, manager driver, subordinate responder, monitor, checker | no | 1.4 |
| Burst address calculation reference function (shared by model and checker) | no | 1.5 |
| AXI4-Stream driver, sink, monitor, checker | no | 1.7 |

## Milestone plan

**1.2: AXI4-Lite manager.** *Paused before any code was written; the AXI
family resumes here.* A synthesizable manager that turns a simple
request port (valid/ready, address, write flag, data, strobes, PROT) into
AXI4-Lite transactions and returns responses in order, with a configurable
number of outstanding transactions. Verification adds a subordinate
responder VIP with configurable READY/response timing and a memory model,
and binds `axil_protocol_checker` to the manager port. Tests cover in-order
responses, outstanding limits, and independent AW/W presentation.

**1.3: AXI4-Lite interconnect.** `axil_demux` (one manager to N
subordinates, address map as parameters, DECERR for unmapped addresses),
`axil_mux` (N managers to one subordinate, round-robin arbitration), then
`axil_xbar` built from them. AXI4-Lite has no IDs, so responses to one
manager must return in issue order. The demux holds new requests that target
a different subordinate while responses are still outstanding. Verification
uses N driver/responder instances and an end-to-end scoreboard; covers
include arbitration fairness and target switching.

**1.4: AXI4 subordinate, single-beat.** `axi_ram` with IDs, AxLEN = 0 only,
responses per ID in order. Introduces the AXI4 VIP.

**1.5: Bursts.** INCR, WRAP, FIXED; narrow transfers (AxSIZE smaller than the
bus); unaligned start addresses; WLAST/RLAST; the 4 KB boundary rule for
INCR bursts. One reference function computes beat addresses and byte lanes
from the spec's formulas and is shared by the model and the checker.

**1.6: AXI4 interconnect.** Demux/mux/crossbar with ID-width extension in
the mux, per-ID ordering, and arbitration. Optionally an AXI4-to-AXI4-Lite
bridge.

**1.7: AXI4-Stream.** Register slice (full-throughput skid buffer), FIFO,
width converter with TKEEP/TSTRB handling, mux/broadcast. Stream VIP and
TVALID/TREADY checker.
