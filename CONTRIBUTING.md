# Contributing

## Workflow

1. Work on one milestone at a time ([docs/roadmap.md](docs/roadmap.md)).
2. Write or update the block datasheet first: parameters, ports, behavior,
   and every design choice beyond the spec. The reference model is written
   from it.
3. Implement RTL; keep it lint-clean (`make lint BLOCK=<block>`).
4. Build the testbench and tests; run them as you go (`make sim TEST=...`).
5. Run the regression, mutation testing, and lint; write the verification
   report; update READMEs and the roadmap.
6. Commit with a message that names the milestone and states what was run.

## Adding a block

Using `axil_regbank` as the template:

```
<family>/<protocol>/rtl/<block>.sv
<family>/<protocol>/assertions/<block>_sva.sv, <block>_bind.sv
<family>/<protocol>/tb/<block>/block.mk          (copy and edit)
<family>/<protocol>/tb/<block>/<block>_tb_cfg_pkg.sv, _env.svh, _model.svh,
                               _scoreboard.svh, _cov.svh, _base_test.svh,
                               _test_factory.svh, _tb_pkg.sv, tb_<block>.sv
<family>/<protocol>/tb/<block>/mutations.txt
<family>/<protocol>/tests/<block>/<block>_<name>_test.svh
<family>/<protocol>/regressions/<block>.list
<family>/<protocol>/docs/<block>.md
reports/<block>.md
```

The Makefile finds `block.mk` automatically. A new test needs a class file,
an `include` in the block's `_tb_pkg.sv`, a line in `_test_factory.svh`, and
a line in the regression list.

## Definition of done (per block)

- [ ] Datasheet complete; design choices labeled as such; spec rules cited by section title
- [ ] `make lint BLOCK=<block>` clean for all parameter sets
- [ ] Protocol checker bound; block-specific SVA bound
- [ ] Directed tests for every documented feature; random test with several seeds
- [ ] Regression passes on every configuration
- [ ] Merged functional coverage 100%, or holes explained in the report
- [ ] `make mutate BLOCK=<block>`: every mutant killed
- [ ] `reports/<block>.md` written with commit, commands, tool versions, results, and what was not run
- [ ] README status tables and roadmap updated

## Rules

- Follow [docs/coding_standards.md](docs/coding_standards.md).
- Do not add protocol requirements that are not in the cited specification
  ([docs/protocol_references.md](docs/protocol_references.md)).
- Do not implement analog, CDR, or SerDes functions in RTL; stop at the
  documented PHY boundary.
- Do not report a block, simulator, or check as passing without a log that
  shows it.
