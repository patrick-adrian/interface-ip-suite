# PCIe Transaction Layer

Transaction layer blocks: TLP parsing and formation, built against the PCI
Express Base Specification, Revision 6.0, Non-Flit Mode (see
[../README.md](../README.md) for the family scope and the TLP stream format).

| Block | Description | Datasheet | Status |
|---|---|---|---|
| `pcie_tlp_rx` | Receive TLP parser: decode, Malformed TLP checks, payload realignment | [docs/pcie_tlp_rx.md](docs/pcie_tlp_rx.md) | Verified (Verilator) |

```
rtl/            synthesizable modules
assertions/     block-specific SVA and bind files
tb/<block>/     testbench (block.mk, environment, model, scoreboard, mutations.txt)
tests/<block>/  test classes
regressions/    regression lists
docs/           datasheets
```

Shared TLP stream verification IP (source driver, monitor, transaction and
packet classes, stream checker, TLP coverage) is in
`verification/{agents,assertions,coverage}/pcie_tlp/`. Shared types are in
`pcie/common/rtl/pcie_pkg.sv`.

```bash
make sim TEST=pcie_tlp_rx_random_test SEED=3 CFG=dw128
make regress LIST=pcie/transaction/regressions/pcie_tlp_rx.list
make lint BLOCK=pcie_tlp_rx
make mutate BLOCK=pcie_tlp_rx
```
