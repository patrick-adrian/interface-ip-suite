# NVM Express

**Status: planned (Phase 6).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

NVMe controller logic (registers, admin and I/O queues, doorbells, command processing) on top of a PCIe endpoint. M.2 is a form factor and has no RTL; see docs/architecture.md ("M.2 and NVMe").

## PHY boundary

Depends on a PCIe endpoint (pcie/ or vendor hard IP); no physical layer of its own.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
