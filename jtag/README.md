# JTAG, boundary scan, and debug access

**Status: planned (Phase 2).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

IEEE 1149.1 TAP controller (IDCODE, BYPASS, SAMPLE/PRELOAD, EXTEST), boundary-scan register cells, then a debug access path into an AXI bus.

## PHY boundary

RTL ends at the TCK/TMS/TDI/TDO/TRST* pins. I/O pad cells and their boundary-scan integration are technology-specific.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
