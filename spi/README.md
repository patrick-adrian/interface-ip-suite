# SPI

**Status: planned (Phase 9).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

SPI master and subordinate controller with configurable CPOL/CPHA mode,
data width, and FIFO.

## PHY boundary

RTL ends at the SCLK/MOSI/MISO/CSn pins. Pad cells are technology-specific.

## Before starting

Pin the mode and width choices in the block datasheet, cite practice in
[docs/protocol_references.md](../docs/protocol_references.md), and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
