# Verification Strategy

How blocks are verified, what "passing" means, and which simulator behaviors
the testbench code works around. The methodology follows the
`riscv-pipelined-cpu` project: class-based environments, a `+TEST=` factory,
`+SEED=` reproducibility, a `TEST PASSED`/`TEST FAILED` banner, bound SVA,
regression lists, and compile-once/run-many regressions with timestamped
results and a `summary.txt`.

## Evidence policy

A block is called verified only when all of the following hold, with logs:

1. Its regression list passes on every configuration in `block.mk`.
2. Merged functional coverage of the regression is 100%, or each hole is
   explained in the block's verification report.
3. `make mutate BLOCK=<block>` kills every mutant: for each injected bug,
   at least one test fails.
4. `make lint BLOCK=<block>` is clean.

Results are recorded in `reports/<block>.md` with the commit, commands, tool
versions, and outcome. Simulators and checks that were not run are stated as
not run.

## Testbench architecture

```
                  +TEST=<name> ──> create_test() ──> <block>_<name>_test::body()
                                                         │ write_at / check_read_at / put
                                                         v
 ┌──────────────── env ─────────────────────────────────────────────────────┐
 │  driver (verification/agents) ──> DUT ──> monitor (verification/agents) │
 │                                    │         │ resp_mbx      │ done_mbx  │
 │  hardware-side interface ──────────┘         v               v           │
 │                                     scoreboard + model   protocol cov    │
 │                                     block coverage                       │
 └──────────────────────────────────────────────────────────────────────────┘
   bound to the DUT: protocol checker (verification/assertions) + block SVA
```

| Component | Role |
|---|---|
| TB interface (`*_tb_if`) | Signals at the widest legal width, with a clocking block for sampling |
| Transaction (`*_txn`) | Stimulus and observation; randomizable |
| Driver | Drives requests with configurable delays and response backpressure; non-blocking `put()` and blocking `write()`/`read()` |
| Monitor | Rebuilds transactions from the bus only; publishes them in the order the DUT produced responses |
| Reference model | Transaction-level model written from the block datasheet, not from the RTL |
| Scoreboard | Checks every monitored transaction against the model, and hardware-side outputs at idle points |
| Protocol checker | Bindable SVA for the protocol's rules, with references to the spec's section titles |
| Block SVA | Design-specific invariants, bound to the RTL |
| Coverage | Protocol coverage (reusable) plus block coverage (register map, hazards) |
| Base test | Reset, `body()`, drain, summary; directed-test helpers with their own expected-value shadow |

Directed tests use a second, deliberately simple oracle (a shadow of the
expected register state kept by the test's own blocking accesses), so their
expectations do not depend on the scoreboard's model. Random tests rely on
the scoreboard.

## Test plan structure

Every block's test list follows the same pattern, adapted to the block:

| Test | Purpose |
|---|---|
| `smoke` | Basic write/read on each feature with zero delays |
| `reset` | Reset values; repeated and back-to-back resets |
| feature tests | One test per documented feature (strobes, access types, decode, ...) |
| channel-timing tests | Independent channel ordering (e.g. AW/W skew), backpressure |
| `throughput` | Documented throughput and latency, measured |
| `random` | Constrained-random traffic in phases with different stimulus shapes, several seeds |

## Pass/fail contract

A run passes only if:

- the simulator exits with status 0,
- the log contains `TEST PASSED`, which `ip_report::final_report` prints only
  when there were zero errors and at least one check, and
- the log contains no `ERROR`, `FATAL`, `%Error`, or `%Fatal` lines.

Any SVA failure, scoreboard mismatch, timeout (`wait_done` response timeout,
`wait_idle` drain timeout), or watchdog expiry (`+MAX_CYCLES`) fails the run.

## Plusargs and make variables

| Make variable | Plusarg | Meaning |
|---|---|---|
| `TEST` | `+TEST=` | Test class name |
| `SEED` | `+SEED=`, `+verilator+seed+` / `-sv_seed` | Positive integer, or `random` (printed in the log). `0` is rejected because Verilator treats it as "pick a random seed" |
| `VERBOSITY` | `+VERBOSITY=` | 0 errors only, 1 normal, 2 debug (every transaction) |
| `CFG` | (defines) | Named DUT configuration from `block.mk` |
| `WAVES=1` | `+WAVES_FILE=` | FST (Verilator) or VCD (xsim) waveform |
| `COV=1` | | Code coverage and SVA cover collection (`coverage.dat`) |
| `PLUSARGS` | | Extra plusargs, e.g. `PLUSARGS=+NUM_TXNS=5000` |
| | `+MAX_ERRORS=`, `+MAX_CYCLES=`, `+TIMEOUT=` | Error print limit, watchdog, drain timeout |

## Coverage

- **Functional coverage** uses a small portable library (`common/tb/ip_coverage.svh`:
  `ip_covergroup`, `ip_coverpoint`, crosses) because Verilator 5.042 ignores
  `covergroup`. Every run writes `func_cov.csv`; `scripts/merge_coverage.py`
  merges a regression's files.
- **SVA covers** (`cover property`) mark protocol corner cases such as AW before
  W, both held with B full, or B and R valid together. They are counted in
  `COV=1` builds; `scripts/sva_cover_report.py` lists hits and never-hit covers.
- **Code coverage** (line, toggle) comes from Verilator in `COV=1` builds; view
  it with `verilator_coverage --annotate`.

## Mutation testing

Coverage shows that stimulus reached a scenario, not that a bug there would
be noticed. Each block has `tb/<block>/mutations.txt`, a list of realistic
bugs (each a line replacement in the RTL). `make mutate` builds each mutant
in `build/mutants/` and runs the regression until a test fails. A surviving
mutant is a missing check, unless the mutation does not change behavior,
which must then be justified in the report.

## Testbench timing convention

All class-based code follows these rules:

1. **Advance time with `` `IP_WAIT_CLK(vif) ``** (from `common/tb/ip_tb_macros.svh`).
   It expands to `@(vif.cb)` on standard simulators and to
   `@(posedge vif.clk)` on Verilator; see the simulator notes below.
2. **Read DUT outputs through the clocking block**, `vif.cb.sig`. Clocking
   inputs sample with `#1step`, giving the value just before the edge.
3. **Drive with non-blocking assignments**, `vif.sig <= value;`, right after
   the wait. Values change after the edge, never racing the DUT's sampling.
4. VALID never depends on READY in drivers. Payload lines carry random values
   while VALID is low (`idle_garbage`), so a DUT that samples without VALID
   fails the scoreboard.

## Randomization

- Constraints express legality (address within range, strobes only on valid
  byte lanes).
- Distributions are chosen in `pre_randomize()` with `$urandom` and pinned by
  constraints: kind, address word, offset, strobe class, and delays. Measured
  with Verilator 5.042 + Z3 over 1000 calls: with `kind` left to the solver,
  74% of transactions were reads. With only the offset pinned, the top word of
  a 64-word space received 16% of addresses.
- Shape stimulus through configuration knobs (`axil_cfg`: `write_pct`,
  delays, READY duty cycles, `allow_unaligned`) and address ranges, not
  inline constraints on picked fields.
- Each `randomize()` call costs several milliseconds with Z3. Long random
  tests are therefore thousands of transactions, not millions; more seeds are
  preferred over longer runs.

## Simulator notes (Verilator 5.042)

Found by minimal reproductions during development. Each workaround is used
throughout the testbench code.

| Behavior | Workaround |
|---|---|
| `covergroup` ignored | Portable coverage library (`ip_coverage.svh`) |
| `@(cb)` misses events when the resumed process issues NBAs; module-level `@(cb)` never fires | `` `IP_WAIT_CLK `` = `@(posedge clk)` on Verilator, reads still via `vif.cb.*` |
| Clocking-block output drives land a cycle late | Drive interface signals with NBAs, not clocking-block outputs |
| Class code reading a continuously driven interface member directly can fail with "Input combinational region did not converge" | Read DUT outputs only through clocking-block variables |
| `dist` weights ignored; solver solutions far from uniform | Pick distributions in `pre_randomize()` |
| Mixed-width shift in a constraint produces an invalid Z3 query (`randomize()` returns 0) | Same-width operands (64-bit) in constraint expressions |
| Calling a method of the calling class inside `randomize() with {}` generates C++ that does not compile | Compute into a local variable first, or use configuration fields |
| `process::srandom` has no effect | Seed with `+verilator+seed+N` |
| `wait(obj.member)` in forked class code crashes | Polling loops on clock edges |
| `##1`, `##[m:n]` in cover properties unsupported | `$past()` formulations |
| Parameterized virtual interfaces in parameterized classes crash | Fixed-width (64-bit) TB interfaces with non-parameterized classes |
| Comments starting with "verilator" parsed as directives | Rephrase (see coding standards) |
| 2-state simulation: `rst_n` may start at 0, so an asynchronous reset never sees a falling edge | Testbench drives a power-on reset edge at `#1` |
| Elaboration `$error` is only a warning | RTL parameter checks use `$fatal` |

`randomize()` needs the Z3 solver installed (`brew install z3`); without it
every call fails.

## xsim (Vivado simulator)

The Makefile has an xsim flow (`SIM=xsim`) mirroring `riscv-pipelined-cpu`.
It has not been run, because Vivado is not installed on the development
machine. The testbench avoids Verilator-only constructs except through
`` `ifdef VERILATOR `` in `ip_tb_macros.svh`. Until a passing xsim regression
is recorded, xsim support is unverified.
