# HDMI TX/RX

**Status: planned (Phase 7).** Nothing is implemented yet; see
[docs/roadmap.md](../docs/roadmap.md).

## Planned scope

TMDS 8b/10b encoding and decoding (DVI 1.0), video timing generation, control periods; data islands only if the HDMI specification is available under license.

## PHY boundary

RTL produces and consumes 10-bit TMDS symbols per channel. Serialization and deserialization use I/O SerDes primitives (OSERDES/ISERDES) or transceivers behind a wrapper; TMDS electrical levels are outside RTL.

## Before starting

Pin the specification revisions in
[docs/protocol_references.md](../docs/protocol_references.md) and follow the
family layout in [docs/architecture.md](../docs/architecture.md).
