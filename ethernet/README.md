# Ethernet MAC

**Status: planned (Phase 3).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

MAC transmit/receive (preamble/SFD, FCS, padding, PAUSE flow control, statistics) with an AXI4-Stream user interface and AXI4-Lite control.

## PHY boundary

RTL ends at a MII/GMII/RGMII-class interface to an external PHY. PCS/PMA for SerDes-based rates (1000BASE-X, 10GBASE-R) use vendor transceivers; DDR I/O for RGMII uses vendor primitives behind a wrapper.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
