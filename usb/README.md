# USB 2.0 and USB 3.x

**Status: planned (Phase 4).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

usb2/: device protocol engine (packet handling, endpoints, control transfers). usb3/: SuperSpeed link and protocol layers.

## PHY boundary

USB 2.0: UTMI+ or ULPI to a USB 2.0 PHY (no analog transceiver in RTL). USB 3.x: PIPE to a SuperSpeed PHY or vendor transceiver.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
