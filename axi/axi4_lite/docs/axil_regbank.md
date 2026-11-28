# axil_regbank: AXI4-Lite Register Bank

AXI4-Lite subordinate with `NUM_REGS` memory-mapped registers of `DATA_W`
bits. Each register bit is either software-writable storage or a read-only
view of a hardware input, chosen per bit at elaboration.

- RTL: [`../rtl/axil_regbank.sv`](../rtl/axil_regbank.sv) (depends on `axi/common/rtl/axi_pkg.sv`)
- Testbench: [`../tb/axil_regbank/`](../tb/axil_regbank/), tests in [`../tests/axil_regbank/`](../tests/axil_regbank/)
- Verification report: [`reports/axil_regbank.md`](../../../reports/axil_regbank.md)

## Features

- AXI4-Lite subordinate (ARM IHI 0022 Issue H.c), 32- or 64-bit data.
- Independent write address and write data channels: either may arrive
  first, and both may arrive in the same cycle.
- One write and one read per cycle, concurrently, while BREADY/RREADY are
  high.
- WSTRB byte-lane writes. Per-bit writable/read-only selection (`WRITE_MASK`)
  and per-register reset values (`RESET_VAL`).
- Hardware side: every register's value, plus single-cycle write and read
  notification pulses.
- No combinational path from any input to any output.

## Parameters

| Parameter | Default | Description |
|---|---|---|
| `ADDR_W` | 12 | AXI address width. Must exceed `log2(DATA_W/8)` and be at most 64, and the register map (`NUM_REGS * DATA_W/8` bytes) must fit in `2**ADDR_W` bytes |
| `DATA_W` | 32 | Data width: 32 or 64 (AXI4-Lite) |
| `NUM_REGS` | 16 | Number of registers, at least 1; need not be a power of two |
| `RESET_VAL` | all 0 | `NUM_REGS*DATA_W` bits; register `i` at `[i*DATA_W +: DATA_W]` |
| `WRITE_MASK` | all 1 | Same layout. Bit = 1: software-writable. Bit = 0: read-only, value from `reg_hw_i` |

Illegal values stop elaboration with `$fatal`.

## Ports

| Port | Dir | Width | Description |
|---|---|---|---|
| `clk_i` | in | 1 | Clock (ACLK) |
| `rst_ni` | in | 1 | Active-low reset (ARESETn): assert asynchronously, release synchronously |
| `s_axil_aw*` | | | AWVALID, AWREADY, AWADDR[`ADDR_W`], AWPROT[3] |
| `s_axil_w*` | | | WVALID, WREADY, WDATA[`DATA_W`], WSTRB[`DATA_W/8`] |
| `s_axil_b*` | | | BVALID, BREADY, BRESP[2] |
| `s_axil_ar*` | | | ARVALID, ARREADY, ARADDR[`ADDR_W`], ARPROT[3] |
| `s_axil_r*` | | | RVALID, RREADY, RDATA[`DATA_W`], RRESP[2] |
| `reg_q_o` | out | `[NUM_REGS][DATA_W]` | Software-visible value of each register |
| `reg_hw_i` | in | `[NUM_REGS][DATA_W]` | Value of the read-only bits (`WRITE_MASK` = 0) |
| `reg_wr_o` | out | `[NUM_REGS]` | One-cycle pulse after an OKAY write to the register |
| `reg_rd_o` | out | `[NUM_REGS]` | One-cycle pulse after an OKAY read of the register |

## Register map and address decode

Register `i` is at byte address `i * DATA_W/8`. The decode uses the word
address only (`ADDR[ADDR_W-1 : log2(DATA_W/8)]`):

| Access | Response | Effect |
|---|---|---|
| Word index < `NUM_REGS` | OKAY | Write or read register `index` |
| Word index ≥ `NUM_REGS` | SLVERR | No register changes, no `reg_wr_o`/`reg_rd_o` pulse; read data is 0 |

- **Byte-offset bits are ignored** (design choice). An unaligned address
  selects the register containing it, and WSTRB alone selects the byte lanes
  written.
- **SLVERR for unmapped addresses** (design choice). The address reached
  this subordinate but does not name a register. DECERR is left to
  interconnect decoders, which use it when no subordinate exists at an
  address.
- **AxPROT is accepted and ignored**: the bank applies no access control.

## Register semantics

For register `i` with mask `M = WRITE_MASK[i]`:

```
reg_q_o[i] = (stored[i] & M) | (reg_hw_i[i] & ~M)
write:       stored[i] = (stored[i] & ~(lane_mask & M)) | (WDATA & lane_mask & M)
             lane_mask = WSTRB expanded to bits
read data:   reg_q_o[i] in the cycle the read is accepted
```

- A write with WSTRB = 0 changes nothing but still completes with OKAY and
  pulses `reg_wr_o`.
- A write to read-only bits is ignored for those bits, and the response is
  OKAY.
- Read-only bits follow `reg_hw_i` combinationally on `reg_q_o`. On the bus,
  they are sampled when the read is accepted.
- Reset loads `RESET_VAL` into the writable bits. `reg_hw_i` is unaffected
  (it is an input).

### Same-cycle read and write

If a read and a write to the same register are accepted in the same cycle,
the read returns the **old** value; the write is visible to later reads.
(The AXI4-Lite read and write channels are independent and the spec imposes
no ordering between them.)

## Timing

- **Latency.** BVALID asserts the cycle after the write is accepted (AW and W
  both received and the B channel free). RVALID asserts the cycle after the
  read is accepted. `reg_wr_o`/`reg_rd_o` pulse in that same cycle, together
  with the updated `reg_q_o` for writes.
- **Throughput.** One write and one read per cycle. Measured: 64 writes and
  64 reads issued back to back completed in 66 cycles, with zero stall cycles
  on AW, W, and AR (`axil_regbank_throughput_test`).
- **Buffering.** AW and W each have a one-entry holding register; each
  response has a one-entry output register. While BREADY is low, the bank
  accepts two writes (one in the response register, one held) and then
  deasserts AWREADY/WREADY. Reads behave the same with RREADY. READY
  outputs depend only on internal state.

## Integration notes

- Drive `reg_hw_i` synchronously to `clk_i`. Asynchronous status signals
  need synchronizers outside this block.
- Use `reg_wr_o[i]` to start actions on a software write (for example a
  "go" bit) and `reg_rd_o[i]` for clear-on-read status implemented outside
  the bank.
- Unused read-only bits can tie `reg_hw_i` to constants. Bits with
  `WRITE_MASK` = 0 have no storage after synthesis optimization.

## Verification summary

Class-based testbench with a reference model and scoreboard, bound AXI4-Lite
protocol checker, block assertions (one-hot pulses, pulse/response
correspondence, read-only bits, writable bits changing only on writes), and
functional coverage. Nine tests run on three configurations (32-bit/16
registers, 64-bit/16 registers, 32-bit/5 registers), and 16 injected RTL bugs
are all detected. Evidence and limits are in the
[verification report](../../../reports/axil_regbank.md).

Not covered yet: reset asserted while transactions are in flight;
synthesis (not run); xsim (not run).
