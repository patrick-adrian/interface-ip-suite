# Verification Report: axil_regbank

| | |
|---|---|
| Block | `axil_regbank` ([datasheet](../axi/axi4_lite/docs/axil_regbank.md)) |
| Commit verified | `d7f0e4d`, clean tree, after `make clean` |
| Date | 2026-11-28 |
| Simulator | Verilator 5.042 (2025-11-02), Z3 5.4.1 |
| Host | macOS 15.1 (Darwin 24.1), Apple Silicon |
| Status | **Verified in Verilator** against the criteria in [verification_strategy.md](../docs/verification_strategy.md) |

## Results

| Check | Command | Result |
|---|---|---|
| RTL lint, 6 parameter sets | `make lint BLOCK=axil_regbank` | Clean (`-Wall`) |
| Regression, 25 runs, 3 configurations | `make regress LIST=axi/axi4_lite/regressions/axil_regbank.list` | **25/25 pass**; 79,569 checks over 26,558 transactions, 0 errors |
| Functional coverage, merged | (written by the regression) | **100%**: `axil_regbank` group 6/6 points, `axil_protocol` group 8/8 points, no holes |
| SVA cover properties | `make regress COV=1 LIST=...` | **27/27 hit** (fewest hits: 1,013, `c_rresp_slverr`) |
| RTL code coverage | same run, `verilator_coverage` | `axil_regbank.sv`: **60/60 lines, 36/36 branches** |
| Mutation testing, 16 injected bugs | `make mutate BLOCK=axil_regbank` | **16/16 killed** |

The regression and coverage outputs are in `reports/regressions/` (git-ignored).
Rerun the commands above to reproduce them.

## Configurations

| CFG | DATA_W | NUM_REGS | ADDR_W | Notes |
|---|---|---|---|---|
| `default` | 32 | 16 | 8 | Unmapped space above the 64-byte map |
| `dw64` | 64 | 16 | 9 | 8-byte lanes, 256 strobe patterns |
| `small` | 32 | 5 | 5 | Register count not a power of two |

The testbench register map uses all three access types: `i % 4` of 0 or 1 is
RW, 2 is MIXED (low half writable), and 3 is RO.

## Tests

| Test | Proves | Runs |
|---|---|---|
| `smoke` | Write/read-back on RW, MIXED, RO registers | default |
| `reset` | Reset values after power-on, after writes, after back-to-back resets of 1 and 17 cycles | all 3 |
| `strobe` | Every WSTRB pattern on every register, including all-zero (no change, still OKAY and a `reg_wr_o` pulse) | default, dw64 |
| `access` | WRITE_MASK per bit, RO bits following `reg_hw_i` without writes, all 8 AxPROT values ignored | default, dw64 |
| `decode` | Unmapped addresses give SLVERR with zero data and no side effects; first unmapped word and top of space do not alias; unaligned addresses ignore the offset, and WSTRB selects lanes | all 3 |
| `aw_w_skew` | All 49 combinations of AW/W delays 0 to 6; 200 pipelined writes with random skew | default, small |
| `backpressure` | With BREADY (RREADY) held low, exactly 2 writes (reads) are accepted and the response is held; drain afterwards; random READY duty cycles of 10%, 50%, 90%, and a random value | default, dw64 |
| `throughput` | 64 writes and 64 reads to the same registers, back to back: completed in 66 cycles with no AW/W/AR stalls (bound: N + 3) | all 3 |
| `random` | 2000 transactions in 4 phases (default, backpressure, unaligned, two hot registers), seeds 1 to 7 | all 3 |

Every run also checks:

- the scoreboard: each response and read value against the reference model;
- the hardware side at idle points: `reg_q_o` against the model, and the
  `reg_wr_o`/`reg_rd_o` pulse counts against the model's OKAY access counts;
- the bound assertions below, continuously.

## Assertions

| Module | Rules |
|---|---|
| `axil_protocol_checker` (AXI4-Lite, reusable) | R1 VALIDs low in reset; R2 no VALID at the first edge after reset; R3 VALID held and payload stable until handshake, no X/Z, on all 5 channels; R4 BVALID only after AW and W handshakes; R5 RVALID only after AR handshake; R6 no EXOKAY |
| `axil_regbank_sva` (block) | S1 `reg_wr_o`/`reg_rd_o` one-hot or zero; S2/S3 pulses coincide with an OKAY response; S4 read-only bits equal `reg_hw_i`; S5 writable bits change only with `reg_wr_o` |

## Mutation testing

Each mutant replaces one line of `axil_regbank.sv` (`axi/axi4_lite/tb/axil_regbank/mutations.txt`).
"Killed by" is the first failing test in regression-list order.

| Mutant | Bug | Killed by | Detected by |
|---|---|---|---|
| `strb_ignored` | WSTRB ignored | `strobe` | Directed read-back |
| `ro_shows_storage` | RO bits show stored value | `smoke` | S4 |
| `reset_value` | Reset to 0 instead of RESET_VAL | `smoke` | Hardware-side check |
| `unmapped_aliases` | Unmapped writes alias, OKAY | `decode` | Directed response check |
| `unmapped_read_okay` | Unmapped reads OKAY | `decode` | Directed response check |
| `slverr_rdata` | Unmapped reads return data | `decode` | Directed data check |
| `raw_forwarding` | Same-cycle read returns new data | `backpressure` | Scoreboard |
| `w_hold_lost` | Held W data dropped | `aw_w_skew` | Directed read-back |
| `aw_hold_lost` | Held AW address dropped | `aw_w_skew` | Directed response check |
| `b_before_w` | BVALID before W | `aw_w_skew` | R4 |
| `b_overwrite` | Pending B overwritten | `backpressure` | Acceptance count |
| `rvalid_dropped` | RVALID dropped without RREADY | `backpressure` | R3 |
| `wr_pulse_missing` | `reg_wr_o` missing for some strobes | `strobe` | S5 |
| `rd_pulse_on_error` | `reg_rd_o` on unmapped read | `decode` | S3 |
| `slow_awready` | AWREADY low while B pending (legal, slower) | `backpressure` | Acceptance count (documented buffering) |
| `valid_during_reset` | RVALID not reset | `smoke` | R1 |

## Not verified

- **Reset during traffic.** Every reset in the tests is applied while the bus
  is idle. The driver has no flush-on-reset support yet.
- **xsim (Vivado simulator).** The flow exists in the Makefile but has not
  been run; Vivado is not installed.
- **Synthesis.** Not run. No Vivado, and the native Yosys frontend cannot
  parse the SystemVerilog used. Area, timing, and synthesis/simulation
  equivalence are unchecked.
- **Formal verification.** Not run. The SVA modules are written to be usable
  by a formal tool.
- **Toggle coverage.** Not collected; only line, branch, and SVA covers.
