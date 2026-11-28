# Coding Standards

Rules for all SystemVerilog in this repository. Existing code follows them.
Where a rule exists because of a tool limitation, the limitation is named so
the rule can be revisited when tools improve.

## Language

- SystemVerilog, IEEE 1800-2017. Files: `.sv` for compilation units, `.svh`
  for files included into packages.
- RTL uses only synthesizable constructs: `always_ff`, `always_comb`,
  `logic`, packages, parameters, `generate`. No `initial` blocks, delays,
  classes, or `$display` in RTL. Elaboration-time `$fatal` for parameter
  checks is allowed.
- No `` `timescale `` in sources. The build sets it (`--timescale 1ns/1ps`,
  `xelab --timescale 1ns/1ps`), which avoids order-dependent defaults.
- Every net is declared explicitly; code must not rely on implicit nets.
- Refer to package items with the qualified name (`axi_pkg::AXI_RESP_OKAY`),
  not wildcard imports, in RTL.

## Naming

| Item | Convention | Example |
|---|---|---|
| Module, package, file | `lower_snake`, family prefix; file = module name | `axil_regbank.sv` |
| Family prefixes | `axi_`, `axil_`, `axis_`, `jtag_`, `eth_`, `usb_`, `pcie_`, `sata_`, `nvme_`, `hdmi_`, generic `prim_` | `axis_fifo` |
| Package | `_pkg` | `axi_pkg` |
| Interface | `_if` | `axil_tb_if` |
| Assertion module, bind file | `_sva`, `_bind` | `axil_regbank_sva` |
| Testbench top | `tb_<block>` | `tb_axil_regbank` |
| Test class | `<block>_<name>_test` | `axil_regbank_strobe_test` |
| Parameter, localparam | `ALL_CAPS`; widths end in `_W` | `DATA_W`, `NUM_REGS` |
| Type | `_t`; enum type `_e` | `axi_resp_t` |
| Input / output port | `_i` / `_o` (`_io` for inout) | `reg_hw_i` |
| Clock / active-low reset | `clk_i` / `rst_ni` | |
| Bus port group | `s_<proto>_` (subordinate), `m_<proto>_` (manager) + spec signal name in lower case | `s_axil_awvalid` |
| Register (flop output) | `_q`; its next-state signal `_d` when one exists | `bvalid_q` |
| Active-low signal | `_n` (port: `_ni`/`_no`) | `rst_n` |
| Generate block | `g_` | `g_reg` |
| Instance | `u_` | `u_dut` |
| Assertion / cover label | `a_` / `c_` | `a_valid_held` |

Bus signal names keep the specification's names (AWVALID → `awvalid`), so a
port list can be checked against the spec by eye.

## Ports and parameters

- Group ports by interface, with a comment line per group.
- Standard buses use flat ports (`s_axil_*`), not SystemVerilog interfaces, at
  RTL boundaries. Flat ports work in every tool and in mixed-language flows.
  Interfaces are used in testbenches.
- Validate parameters at elaboration with `$fatal(1, "...")` inside a
  `generate if`. Use `$fatal`, not `$error`: Verilator reports elaboration
  `$error` as a warning, which a lint-clean build would hide.
- Per-instance tables (reset values, masks) are flat vectors,
  `logic [N*W-1:0]`, entry `i` at `[i*W +: W]`. Some tools mishandle
  parameters with packed 2-D types.

## Clocks and resets

- `always_ff @(posedge clk_i or negedge rst_ni)` for flops with reset.
- Flops that are always qualified by a valid bit (payload holding registers)
  have no reset, which saves area. Their qualifier must have one.
- AXI blocks: reset asserts asynchronously and releases synchronously. VALID
  outputs are low in reset and not asserted at the first edge after release.

## RTL practices

- No combinational path from an input to an output on standard bus
  interfaces unless the protocol permits it and the datasheet says so. READY
  computed from local state only is preferred.
- Lint-clean under `verilator --lint-only -Wall` for every
  `BLOCK_LINT_PARAMS` set. Waive only with a scoped
  `/* verilator lint_off RULE */ ... /* verilator lint_on RULE */` and a
  comment saying why (for example: "AxPROT accepted but not used").
- Comments explain intent and constraints, not syntax.

## Comments that start with "verilator"

Verilator parses any comment whose first word is `verilator` as a directive
and fails on unknown ones (`BADVLTPRAGMA`). Never start a comment, or a
wrapped comment line, with that word. Rephrase it ("the Verilator 5.042
release ..."). Check with:

```bash
rg -n '^\s*//\s*[Vv]erilator' --glob '*.sv*'
```

## File header

```systemverilog
//==============================================================================
//  Module:       <name>
//  File:         <name>.sv
//  Description:  <what it does, in a few lines>
//==============================================================================
```

Testbench classes use `Class:`, and tests use `Test:` with `Intent:`, giving the
behavior the test proves.

## Formatting

- 4-space indentation, no tabs. Lines up to about 100 characters.
- `begin`/`end` on the same line as the controlling statement.
- Align port declarations and assignments in columns where it helps reading.

## Testbench code

- Classes in packages, one class per `.svh` file, included by the package.
- Testbench timing convention (see [verification_strategy.md](verification_strategy.md)):
  advance time with `` `IP_WAIT_CLK(vif) ``, read DUT outputs through the
  clocking block (`vif.cb.sig`), drive with non-blocking assignments to
  `vif.sig`.
- Report through `ip_report` (`info`, `error`, `check`, `fatal`), never bare
  `$display` for results. Every comparison is an `ip_report::check` so the
  check count in the summary is meaningful.
- Stimulus distribution is chosen in `pre_randomize()` with `$urandom`;
  constraints express legality. Do not rely on `dist` or on the solver to
  spread values.
