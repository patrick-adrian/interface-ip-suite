# common/

Infrastructure shared by every IP family. Nothing here depends on a specific
protocol.

| Directory | Contents |
|---|---|
| `rtl/` | Synthesizable primitives with the `prim_` prefix (FIFOs, skid buffers, arbiters, synchronizers). Empty until the first block needs one (expected at AXI milestone 1.3) |
| `assertions/` | `vr_handshake_sva`: generic VALID/READY rules (VALID held until handshake, payload stable while stalled, no X/Z) with handshake, stall, and back-to-back covers |
| `tb/` | `ip_tb_pkg` (`ip_report` for reporting and pass/fail, `ip_coverage` portable coverage library) and `ip_tb_macros.svh` (`` `IP_WAIT_CLK ``) |

See [../docs/verification_strategy.md](../docs/verification_strategy.md) for how the testbench pieces are used.
