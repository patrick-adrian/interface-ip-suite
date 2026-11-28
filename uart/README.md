# UART

**Status: planned (Phase 10).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

Asynchronous serial with configurable baud rate, framing, and FIFO. A
16550-compatible register model may be used if chosen in the block datasheet.

## PHY boundary

RTL ends at the TX/RX pins (optional RTS/CTS). Electrical levels such as
TIA-232 are out of scope.

## Before starting

Document framing and register choices in the block datasheet, cite practice
in [docs/protocol_references.md](../docs/protocol_references.md), and follow
the family layout in [docs/architecture.md](../docs/architecture.md).
