# AXI4-Lite

AXI4-Lite is the single-beat subset of AXI4 (ARM IHI 0022 Issue H.c,
"AXI4-Lite" chapter): every transaction has burst length 1; the data bus is
32 or 64 bits; there are no ID signals, so responses return in request order;
there are no exclusive accesses (no EXOKAY); AxPROT is present.

| Block | Description | Datasheet | Status |
|---|---|---|---|
| `axil_regbank` | Subordinate register bank | [docs/axil_regbank.md](docs/axil_regbank.md) | Verified (Verilator) |

```
rtl/            synthesizable modules
assertions/     block-specific SVA and bind files
tb/<block>/     testbench (block.mk, environment, model, scoreboard, mutations.txt)
tests/<block>/  test classes
regressions/    regression lists
docs/           datasheets
```

Shared AXI4-Lite verification IP (driver, monitor, protocol checker,
protocol coverage) is in `verification/{agents,assertions,coverage}/axi4_lite/`.

```bash
make sim TEST=axil_regbank_random_test SEED=3
make regress LIST=axi/axi4_lite/regressions/axil_regbank.list
make lint BLOCK=axil_regbank
make mutate BLOCK=axil_regbank
```
