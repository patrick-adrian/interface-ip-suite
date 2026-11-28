# PCI Express

**Status: planned (Phase 5).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

Transaction layer (TLP formation and parsing, configuration space) and data-link layer, against a PIPE PHY or a vendor PCIe hard IP's user interface.

## PHY boundary

No SerDes, CDR, or electrical idle detection in RTL. The boundary is PIPE, or the vendor hard IP, which then provides the PHY and often the data-link layer.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
