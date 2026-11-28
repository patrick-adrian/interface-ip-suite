# Verification Report: pcie_tlp_rx

| | |
|---|---|
| Block | `pcie_tlp_rx` ([datasheet](../pcie/transaction/docs/pcie_tlp_rx.md)) |
| Tree verified | Sources of `ceafa94`, run after `make clean` before committing, on a parent that differs from `ceafa94`'s only in `web/` |
| Date | 2026-11-28 |
| Simulator | Verilator 5.042 (2025-11-02), Z3 5.4.1 |
| Host | macOS 15.1 (Darwin 24.1), Apple Silicon |
| Specification | PCI Express Base Specification Revision 3.0, **not obtained** (rules cited by section title; see [protocol_references.md](../docs/protocol_references.md)) |
| Status | **Verified in Verilator** against the criteria in [verification_strategy.md](../docs/verification_strategy.md), for the rules as stated in the datasheet |

## Results

| Check | Command | Result |
|---|---|---|
| RTL lint, 5 parameter sets | `make lint BLOCK=pcie_tlp_rx` | Clean (`-Wall`) |
| Regression, 37 runs, 4 configurations | `make regress LIST=pcie/transaction/regressions/pcie_tlp_rx.list` | **37/37 pass**; 515,620 checks over 26,891 TLPs, 0 errors |
| Functional coverage, merged | (written by the regression) | **100%**: `pcie_tlp_rx` group 12/12 points, `pcie_tlp` group 7/7 points, no holes |
| SVA cover properties | `make regress COV=1 LIST=...` | **25/25 hit** (fewest hits: 457, `c_flush_waits`) |
| RTL code coverage | same run, `verilator_coverage` | `pcie_tlp_rx.sv`: **155/155 lines, 581/585 branches** (the 4 misses are unreachable, see below) |
| Mutation testing, 21 injected bugs | `make mutate BLOCK=pcie_tlp_rx` | **21/21 killed** |

The regression and coverage outputs are in `reports/regressions/` (git-ignored).
Rerun the commands above to reproduce them.

The four missed branches are the "payload starts in lane 0" arms of
`if (s_lane == '0)` and of the `off_sel` select, in the `DATA_W = 256`
build. With 8 lanes the payload starts in lane 3 or 4, so those arms are
constant-false there; they are taken in the 64- and 128-bit builds.

## Configurations

| CFG | DATA_W | Lanes | CHECK_OPTIONAL |
|---|---|---|---|
| `default` | 64 | 2 | 1 |
| `dw128` | 128 | 4 | 1 |
| `dw256` | 256 | 8 | 1 |
| `nochk` | 64 | 2 | 0 |

## Tests

| Test | Proves | Runs |
|---|---|---|
| `smoke` | Well-formed TLPs of the common kinds parse with the expected kind, header, and payload | default, dw128, dw256 |
| `kinds` | All 256 Fmt/Type combinations decode as in an independent table in the test; prefixes and undefined encodings give one empty beat with the right error | default, nochk |
| `align` | Every header size × digest × payload length 1 to 3N+2, plus 1023 and 1024 DW (MWr, CplD, MsgD), and TLPs without payload: payload realigned to lane 0, correct beat count; back to back, then with gaps and random TREADY | default, dw128, dw256 |
| `malformed` | Each mandatory check: payload short or long by 1 to 3 DW and by one or two beats, digest missing, extra DWs after TLPs without payload, truncation at every header position, prefix, reserved Fmt, a TLP longer than the 4095-beat input counter; priority between checks | all 4 |
| `optional` | I/O and Configuration Request field rules; reserved bits (Attr[2], TH, DW0 bits 23 and 19) not checked; all 256 First/Last DW BE pairs for 4 request shapes; 4-KB boundary for 5 lengths; priority. In `nochk`, none of these is reported | all 4 |
| `mps` | Each Max_Payload_Size encoding 0 to 7, at the limit and one DW over, for MWr, CplD, and MsgD; a 1024-DW read is not checked against it | default, dw128, dw256 |
| `backpressure` | With TREADY held low the input stalls once the output buffer is full and the output beat is held; random TREADY duty cycles of 10%, 50%, 90% | default, dw128, dw256 |
| `throughput` | Back to back with TREADY high: input stall cycles equal the number of flush cycles predicted by the datasheet formula (3, 3, and 36 for 28, 44, and 76 TLPs at 64, 128, 256 bits); last output beat one cycle after the last input beat (two with a flush) for every short shape; cut-through for long TLPs | default, dw128, dw256 |
| `reset` | Reset while idle, in the middle of an input TLP (with and without gaps), with the output buffer full, and during random traffic with backpressure; traffic after each reset parses correctly and nothing from before the reset is emitted | default, dw128, dw256 |
| `random` | 2000 TLPs of every kind in 5 phases (back to back; gaps and backpressure; 25% malformed; small Max_Payload_Size; short TLPs only), seeds 1 to 9 | all 4 |

Every run also checks:

- the scoreboard: each output TLP against the reference model's prediction
  for the TLP the monitor saw at the input (kind, error, header, payload,
  beat count, header sideband constant across beats), and against the
  directed expectation where the test gave one;
- that the input monitor's raw DWs equal the stimulus the driver packed;
- the bound assertions below, continuously.

The reference model (`pcie_tlp_rx_model.svh`) is written from the datasheet
and formulates the optional checks differently from the RTL: byte-level
contiguity for byte enables and 64-bit address arithmetic for the 4-KB rule.

## Assertions

| Module | Rules |
|---|---|
| `pcie_tlp_stream_checker` (TLP stream, reusable), bound to the input and output ports | T1 TVALID low in reset; T2 TVALID held and kept data, TKEEP, TLAST, sideband stable until handshake, no X/Z; T3 TKEEP contiguous from lane 0; T4 TKEEP full except on the last beat; T5 no empty beats (allowed on the output only for single-beat TLPs) |
| `pcie_tlp_rx_sva` (block) | B1 `m_tlp_tvalid` low during reset; B2 header and kind constant within a TLP; B3 payload never exceeds the announced Length; B4 error-free TLP carries exactly the announced payload; B5 prefix and undefined Fmt/Type give one empty beat with the matching error; B6 header DW3 = 0 for 3-DW headers; B7 `s_tlp_tready` low exactly when the output buffer is full or a flush is pending |

## Mutation testing

Each mutant replaces one line of `pcie_tlp_rx.sv` (`pcie/transaction/tb/pcie_tlp_rx/mutations.txt`).
"Killed by" is the first failing test in regression-list order. "Scoreboard"
covers both the model comparison and directed expectations.

| Mutant | Bug | Killed by | Detected by |
|---|---|---|---|
| M01 | Max_Payload_Size limit one DW too large | `mps` | Scoreboard |
| M02 | Reserved Max_Payload_Size encodings not mapped to 4096 bytes | `mps` | Scoreboard |
| M03 | 4-KB check flags a request ending exactly at the boundary | `align` | Scoreboard |
| M04 | 4-DW header address taken from DW2 | `align` | Scoreboard |
| M05 | Header DW3 not cleared for 3-DW headers | `smoke` | Scoreboard |
| M06 | Input accepted during the flush cycle | `smoke` | B7 |
| M07 | Digest not counted in the expected TLP size | `kinds` | Scoreboard |
| M08 | Realignment wrong when the payload starts in lane 0 | `smoke` | Scoreboard |
| M09 | Final payload beat emitted before the TLP ends | `kinds` | Scoreboard |
| M10 | Truncated TLP reported as a Length mismatch | `malformed` | Scoreboard |
| M11 | No QW-aligned 2-DW byte-enable exception | `align` | Scoreboard |
| M12 | Length-1 request with non-zero Last DW BE accepted | `optional` | Scoreboard |
| M13 | AT not checked on I/O and Configuration Requests | `optional` | Scoreboard |
| M14 | Message decode checks only Type[4] | `kinds` | Scoreboard |
| M15 | Flush started with no payload past the start lane | `malformed` | Scoreboard |
| M16 | Flush beat written into a full output buffer | `backpressure` | T2 (output payload changed while stalled) |
| M17 | Missing header DWs keep the previous TLP's values | `malformed` | Scoreboard |
| M18 | Flush beat takes the next beat's error code | `smoke` | Scoreboard |
| M19 | Pending flush dropped when the buffer is full | `align` | B2 |
| M20 | Max_Payload_Size applied to TLPs without data | `mps` | Scoreboard |
| M21 | Input beat counter wraps instead of saturating | `malformed` | Scoreboard |

M21 and the hold-register paths in the 256-bit build were not reached by the
first version of the tests (code coverage showed the misses). The
`malformed` test gained the one- and two-beat extra-DW cases and the
4100-beat TLP, which reach both.

## Not verified

- **Against the specification document.** The PCIe Base Specification is
  members-only and was not available. The checks implement the rules as
  stated in the datasheet, cited by section title; those citations, and the
  mandatory/optional classification, must be confirmed against Revision 3.0.
- **A real upstream.** No data-link layer or vendor hard IP drives the block;
  the stimulus is the suite's own TLP source driver. No interoperability is
  claimed.
- **Changing `cfg_max_payload_i` during a TLP.** The datasheet forbids it;
  the tests change it only while idle.
- **xsim (Vivado simulator).** The flow exists in the Makefile but has not
  been run; Vivado is not installed.
- **Synthesis.** Not run (no Vivado or slang-capable Yosys). Area, timing,
  and synthesis/simulation equivalence are unchecked.
- **Formal verification.** Not run. The SVA modules are written to be usable
  by a formal tool.
- **Toggle coverage.** Not collected; only line, branch, and SVA covers.
