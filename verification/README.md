# verification/

Reusable verification IP, organized by protocol. Nothing here knows about a
specific DUT; block-specific models, scoreboards, and environments live with
their block (`<family>/<protocol>/tb/<block>/`).

| Directory | Contents |
|---|---|
| `agents/axi4_lite/` | `axil_tb_if` (64-bit TB interface with clocking block), `axil_vip_pkg`: `axil_cfg`, `axil_txn`, `axil_master_driver`, `axil_monitor` |
| `assertions/axi4_lite/` | `axil_protocol_checker`: bindable SVA for the AXI4-Lite rules (reset, handshake, channel dependencies, response encodings) |
| `coverage/axi4_lite/` | `axil_protocol_cov`: transaction kinds and responses, AW/W ordering, strobe classes, response stalls, request spacing |
| `scoreboards/` | Generic comparators, added when two blocks need the same one. Empty so far |

Testbench interfaces are fixed at the widest legal width (64-bit address and
data for AXI4-Lite) and classes are not parameterized, because the Verilator
5.042 release crashes on parameterized virtual interfaces inside
parameterized classes. Each block connects its DUT to the low bits, and the
agent masks to the configured widths (`axil_cfg.addr_w`, `data_w`).
