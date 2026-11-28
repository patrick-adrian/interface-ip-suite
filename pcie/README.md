# PCI Express

**Status: Phase 5 started.** The first block, `pcie_tlp_rx`, is verified in
Verilator; see [docs/roadmap.md](../docs/roadmap.md).

Built against the PCI Express Base Specification, **Revision 3.0**. The
specification is available to PCI-SIG members only, and a copy has not been
available so far: rules are cited by section title and must be checked
against the document before compliance is claimed (see
[docs/protocol_references.md](../docs/protocol_references.md)).

```
pcie/
  common/rtl/pcie_pkg.sv    TLP header layouts, Fmt/Type encodings, kinds, error codes
  transaction/              transaction layer blocks       (README.md)
  data_link/                data-link layer blocks         (planned)
```

## Blocks

| Block | Layer | Role | Status |
|---|---|---|---|
| [`pcie_tlp_rx`](transaction/docs/pcie_tlp_rx.md) | Transaction | Receive TLP parser: decode, Malformed TLP checks, payload realignment | Verified (Verilator) |
| `pcie_tlp_tx` | Transaction | TLP formatter: header sideband + payload to TLP stream | Milestone 5.2 |
| Completer | Transaction | Request decode to a local bus, Completion generation, Unsupported Requests | Milestone 5.3 |
| Configuration space | Transaction | Type 0 header and PCI Express Capability | Milestone 5.4 |

## Scope and PHY boundary

The suite implements digital protocol logic only: no SerDes, CDR, analog
equalization, or electrical idle detection in RTL. There are two integration
points:

- **Vendor PCIe hard IP.** The hard IP provides the PHY, the data-link layer,
  and often part of the transaction layer. The transaction blocks attach to
  its user interface through a small adapter to the TLP stream below (byte
  order, header placement, and straddling differ between vendors).
- **PIPE** (*PHY Interface for PCI Express*). A PIPE PHY provides the SerDes
  and analog functions. The suite would then also need the data-link layer
  (DLLPs, Ack/Nak, replay, LCRC, sequence numbers) and the logical PHY
  (LTSSM, ordered sets, framing, scrambling). These are later milestones and
  start with pinning a PIPE revision.

The transaction layer blocks come first because both integration points
need them.

## TLP stream

All transaction layer blocks exchange TLPs in this format. It is a design
definition of this repository, not a PCI Express interface; the reusable
checker `verification/assertions/pcie_tlp/pcie_tlp_stream_checker.sv`
enforces it.

| Signal | Width | Meaning |
|---|---|---|
| `tvalid`, `tready` | 1 | Handshake: a beat transfers when both are high |
| `tdata` | `DATA_W` (64, 128, 256) | `N = DATA_W/32` DW lanes; byte `k` of the beat at `[8k +: 8]` |
| `tkeep` | `N` | One bit per DW lane |
| `tlast` | 1 | Last beat of a TLP |

- **Byte order**: bytes appear in link transmission order, so a TLP's first
  byte is `tdata[7:0]` of its first beat. A header DW in the specification's
  bit numbering (first byte in bits `[31:24]`) is the byte-reversed lane.
- **Packing**: each TLP starts in lane 0 of a new beat. `tkeep` is contiguous
  from lane 0 and all ones on every beat but the last.
- **Handshake**: once `tvalid` is high it stays high until the transfer; the
  kept data, `tkeep`, `tlast`, and any sideband are stable meanwhile.
  `tvalid` is low during reset.
- **Empty beats** (`tkeep = 0`) are allowed only where a port's datasheet
  says so: a parsed-payload port uses one for a TLP without payload.
  Raw TLP ports never carry empty beats.
- **Sideband**: ports that carry a parsed header (`hdr`, `kind`, `err`) hold
  it constant across a TLP's beats unless the datasheet says otherwise.

## Architecture decisions

- **Flat ports**, `s_tlp_*` for inputs and `m_tlp_*` for outputs. Interfaces
  are used only in testbenches.
- **Clock and reset**: one `clk_i`, active-low `rst_ni`, asynchronous assert
  and synchronous release.
- **Shared definitions** in `pcie_pkg`: header DW layouts in the
  specification's bit numbering, Fmt/Type encodings, the decoded TLP kind,
  and receive error codes.
- **Revision 3.0 field meanings.** DW0 bits 23 and 19 are Reserved (later
  revisions use them for 10-bit tags) and are never checked.

## Verification IP

| Item | Available | Milestone |
|---|---|---|
| `pcie_tlp_tb_if`: 256-bit TLP stream TB interface with clocking block | yes | 5.1 |
| `pcie_tlp_vip_pkg`: configuration, TLP transaction (legal randomization per kind, malformation controls), raw packet, source driver, monitor | yes | 5.1 |
| `pcie_tlp_stream_checker`: bindable SVA for the TLP stream format | yes | 5.1 |
| `pcie_tlp_cov`: TLP kinds, header sizes, TC, attributes, DW0 flags, message routing, completion status | yes | 5.1 |
| Parsed-TLP monitor and sink (header sideband + payload), generic | no (block-local in `pcie_tlp_rx` tb) | 5.2 |
| Completer and requester models with a memory, completion checker | no | 5.3 |

## Milestone plan

**5.1: `pcie_tlp_rx`.** Done; see the [verification report](../reports/pcie_tlp_rx.md).

**5.2: `pcie_tlp_tx`.** The inverse of the parser: header sideband plus a
lane-0-aligned payload stream in, TLP stream out, with optional digest
placeholder. Verification reuses the TLP VIP and checks the output with the
parser in loopback as well as with the model.

**5.3: Completer.** Turns received Memory and I/O Requests into accesses on a
simple local bus (or AXI4-Lite through the AXI family), and generates
Completions (Byte Count, Lower Address, status), including Unsupported
Request handling. Requires pinning the "Completion Rules" and "Handling of
Received TLPs" details.

**5.4: Configuration space.** Type 0 configuration header and the PCI
Express Capability (Device Control drives `cfg_max_payload_i`), serving
Configuration Requests.

Later: requester with tag management and completion reassembly; transaction
layer flow control credits; data-link layer; logical PHY over PIPE. Each is
planned in detail when the previous milestone is done.
