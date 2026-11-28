# I2C

**Status: planned (Phase 8).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

I2C master and subordinate controller with 7-bit addressing, clock
stretching, and multi-master arbitration.

## PHY boundary

RTL ends at the SCL/SDA pins. Pad cells and external pull-ups are
technology-specific.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
