# Serial ATA

**Status: planned (Phase 6).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

Transport and link layers, OOB sequencing control; possibly an AHCI host controller.

## PHY boundary

PIPE (SATA mode) or vendor transceivers provide serialization, OOB signal detection, and CDR.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
