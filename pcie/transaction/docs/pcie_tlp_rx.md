# pcie_tlp_rx: PCIe TLP Receive Parser

Receive-side Transaction Layer Packet (TLP) parser. It takes TLPs as a byte
stream from a data-link layer or the user interface of a PCIe hard IP,
decodes Fmt/Type, applies the Malformed TLP checks listed below, strips the
header and TLP Digest, and forwards the payload realigned to lane 0 with the
header as sideband.

- RTL: [`../rtl/pcie_tlp_rx.sv`](../rtl/pcie_tlp_rx.sv) (depends on `pcie/common/rtl/pcie_pkg.sv`)
- Testbench: [`../tb/pcie_tlp_rx/`](../tb/pcie_tlp_rx/), tests in [`../tests/pcie_tlp_rx/`](../tests/pcie_tlp_rx/)
- Verification report: [`reports/pcie_tlp_rx.md`](../../../reports/pcie_tlp_rx.md)

## Specification

PCI Express Base Specification, **Revision 6.0** (PCI-SIG), **Non-Flit
Mode**, chapter "Transaction Layer Specification". Rules are cited by
section title and were checked against the document on 2026-12-01 (see
[protocol_references.md](../../../docs/protocol_references.md)). Flit Mode,
which uses a different header format, is not supported. Anything not traced
to a cited rule is labeled a design choice.

The block was first written against Revision 3.0 without the document. The
check against 6.0 changed three things: DMWr is decoded, byte enables are
not checked where they carry a Steering Tag, and AT is no longer checked on
I/O and Configuration Requests.

## Features

- Decodes every Fmt/Type combination defined in Revision 6.0 Non-Flit Mode
  (19 TLP kinds), and identifies TLP Prefixes and undefined encodings.
- 64-, 128-, or 256-bit stream (2, 4, or 8 DW lanes); 3- and 4-DW headers;
  payloads of 1 to 1024 DW; optional TLP Digest.
- Mandatory Malformed TLP checks: TLP size against header, Length, and
  digest; Max_Payload_Size. Optional checks (I/O and Configuration Request
  fields, byte enables, 4-KB boundary) selected by a parameter.
- Cut-through: payload beats are forwarded before the TLP ends; the error
  code is final on the last output beat.
- One input beat per cycle. No combinational path from any input to any
  output.

## Parameters

| Parameter | Default | Description |
|---|---|---|
| `DATA_W` | 64 | Stream width: 64, 128, or 256 bits (`N = DATA_W/32` DW lanes) |
| `CHECK_OPTIONAL` | 1 | 1: apply the checks the specification lists as optional for receivers (error codes 6 to 8). 0: those codes are never reported |

Illegal values stop elaboration with `$fatal`. A 32-bit stream is not
supported (design choice).

## Ports

| Port | Dir | Width | Description |
|---|---|---|---|
| `clk_i` | in | 1 | Clock |
| `rst_ni` | in | 1 | Active-low reset: assert asynchronously, release synchronously |
| `cfg_max_payload_i` | in | 3 | The receiver's Rx_MPS_Limit as a Max_Payload_Size encoding (the Device Control register field, or Max_Payload_Size Supported when Rx_MPS_Fixed is set; "TLPs with Data Payloads - Rules" covers Multi-Function Devices). Change only while no TLP is in progress |
| `s_tlp_tvalid`, `s_tlp_tready` | in, out | 1 | Input handshake |
| `s_tlp_tdata` | in | `DATA_W` | Input data, byte `k` of the beat at `[8k +: 8]` |
| `s_tlp_tkeep` | in | `N` | One bit per DW |
| `s_tlp_tlast` | in | 1 | Last beat of a TLP |
| `m_tlp_tvalid`, `m_tlp_tready` | out, in | 1 | Output handshake |
| `m_tlp_tdata`, `m_tlp_tkeep`, `m_tlp_tlast` | out | `DATA_W`, `N`, 1 | Payload stream |
| `m_tlp_hdr` | out | 128 | Header: DW `i` at `[32i +: 32]`, constant for all beats of a TLP |
| `m_tlp_kind` | out | 5 | `pcie_pkg::tlp_kind_e`, constant for all beats of a TLP |
| `m_tlp_err` | out | 4 | `pcie_pkg::tlp_err_e`; meaningful on the last beat only |

Both streams use the family's TLP stream format
([pcie/README.md, "TLP stream"](../../README.md#tlp-stream)): DW lanes in
link transmission order, `tkeep` contiguous from lane 0 and all ones except
on the last beat. The input must not contain empty beats. The output
contains one empty beat (`tkeep` = 0) for each TLP without payload.

## Header sideband

`m_tlp_hdr` holds the first four DWs of the TLP as received, each in the
specification's bit numbering: bits `[31:24]` of a DW are its first byte on
the link (the byte the specification draws as "+0"), so DW0 bit 31 is Fmt[2].
The stream lanes are in link byte order, so each header DW is the
byte-reversed lane. Header DWs the TLP did not contain read as 0. DW3 reads
as 0 when Fmt gives a 3-DW header, since that DW is payload.

`m_tlp_kind` is the decoded Fmt/Type ("Common Packet Header Fields for
Non-Flit Mode"):

| Fmt | Type | Kind |
|---|---|---|
| 000, 001 | 0 0000 | `TLP_MRD` (3- or 4-DW header) |
| 000, 001 | 0 0001 | `TLP_MRDLK` |
| 010, 011 | 0 0000 | `TLP_MWR` |
| 000 / 010 | 0 0010 | `TLP_IORD` / `TLP_IOWR` |
| 000 / 010 | 0 0100 | `TLP_CFGRD0` / `TLP_CFGWR0` |
| 000 / 010 | 0 0101 | `TLP_CFGRD1` / `TLP_CFGWR1` |
| 001 / 011 | 1 0rrr | `TLP_MSG` / `TLP_MSGD` (rrr: routing) |
| 000 / 010 | 0 1010 | `TLP_CPL` / `TLP_CPLD` |
| 000 / 010 | 0 1011 | `TLP_CPLLK` / `TLP_CPLDLK` |
| 010, 011 | 0 1100 / 0 1101 / 0 1110 | `TLP_FETCHADD` / `TLP_SWAP` / `TLP_CAS` |
| 010, 011 | 1 1011 | `TLP_DMWR` (Deferrable Memory Write) |
| 100 | any | `TLP_PREFIX` |
| other | | `TLP_UNDEF` |

Fmt 000 with Type 1 1011 is the deprecated TCfgRd. The specification says a
receiver that does not implement Trusted Configuration Space must treat it as
Malformed, so it decodes as `TLP_UNDEF`.

DMWr is decoded and checked like a Memory Write. Whether the consumer
supports it is not this block's concern: a consumer without DMWr Completer
support handles a well-formed DMWr as an Unsupported Request, and in some
devices it is forbidden to treat one as Malformed ("Deferrable Memory
Write").

## Checks

Every non-zero error code means the TLP is a Malformed TLP. When several
rules are broken, the lowest code is reported (design choice; the
specification does not order them).

| Code | Name | Rule | Spec section (title) | Receiver check |
|---|---|---|---|---|
| 1 | `TLP_ERR_PREFIX` | Fmt = 100b: the TLP starts with a TLP Prefix, which this block does not support | "Local TLP Prefix Processing", "End-End TLP Prefix Processing - Non-Flit Mode" | Mandatory for a receiver that supports no TLP Prefixes (with Extended Fmt Field Supported set) |
| 2 | `TLP_ERR_FMT_TYPE` | Reserved Fmt (101b, 110b, 111b), a Fmt/Type combination not defined, or the deprecated TCfgRd | "Common Packet Header Fields for Non-Flit Mode", "Handling of Received TLPs" | Mandatory |
| 3 | `TLP_ERR_TRUNCATED` | The TLP ends before its header does | "TLPs with Data Payloads - Rules", "TLP Digest Rules - Non-Flit Mode Only" (TLP size) | Mandatory (a separate code is a design choice) |
| 4 | `TLP_ERR_MPS` | TLP with data whose Length exceeds the Rx_MPS_Limit | "TLPs with Data Payloads - Rules" | Mandatory |
| 5 | `TLP_ERR_LENGTH` | TLP size differs from header + payload (Length, for TLPs with data) + digest (TD) | "TLPs with Data Payloads - Rules", "TLP Digest Rules - Non-Flit Mode Only" | Mandatory |
| 6 | `TLP_ERR_IO_CFG` | I/O or Configuration Request with TC ≠ 0, Attr[1:0] ≠ 0, Length ≠ 1, or Last DW BE ≠ 0 | "Memory, I/O, and Configuration Request Rules" | Optional |
| 7 | `TLP_ERR_BYTE_EN` | Memory (including DMWr), I/O, or Configuration Request: Length 1 with Last DW BE ≠ 0; Length > 1 with First or Last DW BE = 0; non-contiguous byte enables, except in a QW-aligned 2-DW Memory Request. Not applied where the byte carries a Steering Tag (below) | "First/Last DW Byte Enables Rules" | Optional |
| 8 | `TLP_ERR_4KB` | Memory Read, Read Locked, Write, or DMWr whose address and length cross a 4-KB boundary | "Memory, I/O, and Configuration Request Rules" | Optional |

Details:

- **Length 0** encodes 1024 DW. For TLPs without data the Length field is
  not used for any check (it is reserved for some kinds).
- **Max_Payload_Size**: encodings 000b to 101b are 128 to 4096 bytes. The
  reserved encodings 110b and 111b are treated as 4096 bytes (design choice).
- **Reserved bits are never checked**, including DW0 bit 17 (formerly LN),
  and Attr[2] and TH on I/O and Configuration Requests. DW0 bits 23 and 19
  are Tag[9:8] and are passed through.
- **Steering Tag**: in Memory Read, Memory Read Locked, and DMWr Requests
  with TH set, DW1 bits [7:0] are ST[7:0] and the byte enables are implied
  ("First/Last DW Byte Enables Rules", "TPH Rules"), so code 7 is not
  checked for them. Treating Memory Read Locked as a Memory Read Request
  here is an interpretation; the specification's type table names it
  "Memory Read Request-Locked". Memory Writes carry ST in the Tag byte and
  keep their byte enables.
- **AT on I/O and Configuration Requests** must be 00b, but the
  specification says receivers are "not required or encouraged to check
  this", so it is not checked.
- **Extended Fmt Field Supported** is assumed set, which is what makes
  reserved Fmt values and unsupported TLP Prefixes Malformed (codes 1 and 2).
  With the bit clear, the specification leaves TLPs with Fmt[2] set
  undefined.
- **Not checked** (passed through in `m_tlp_hdr` for the consumer): ECRC
  (the digest is stripped without checking, as allowed for receivers that do
  not support ECRC, "TLP Digest Rules - Non-Flit Mode Only"); EP (Poisoned); Message Codes and
  routing; Completion fields; AtomicOp operand sizes and alignment (a
  Completer check); DMWr lengths supported; Max_Read_Request_Size; TLP
  Processing Hints; Requester ID and Tag.
- With `CHECK_OPTIONAL = 0` the optional rules are not evaluated, and a TLP
  breaking only those rules is reported with code 0.

## Output behavior

Every input TLP gives exactly one output TLP.

- **Payload**: the payload DWs the header announces, as far as the TLP
  contained them, starting in lane 0 of the first output beat. Byte order
  within each DW is unchanged. The digest and any DWs beyond the announced
  payload are dropped. A TLP with `P` payload DWs gives `max(1, ceil(P/N))`
  beats; `P = 0` gives one beat with `tkeep = 0`.
- **TLP Prefix and undefined Fmt/Type**: the whole input TLP is consumed and
  one empty beat is emitted, with error code 1 or 2.
- **Errors**: payload beats leave before the TLP ends, so the consumer must
  be able to discard a TLP whose last beat reports an error (for example by
  buffering it until `m_tlp_tlast`). Reporting the Malformed TLP, as the
  specification requires, is also the consumer's job.

## Timing

Let `H` be the header size (3 or 4 DW), `L` the payload length, `T` the
TLP size in DW, `S = H mod N` the lane of the first payload DW, and
`B0 = H div N` its input beat.

- **Throughput**: one input beat per cycle while `m_tlp_tready` is high,
  except for one stall cycle after each TLP that needs a flush cycle. That is
  a TLP with `S ≠ 0`, `L > 0`, and `(T−1) div N = B0 + (L−1) div N`: its last
  input beat carries payload DWs in lanes `S` and above, which form one more
  output beat after the input TLP ends. With `DATA_W = 64` this is a 3-DW
  header TLP without digest and with odd `L`. Measured back to back with
  `pcie_tlp_rx_throughput_test`: the input stalled exactly once per flush
  cycle at every width (3, 3, and 36 stall cycles for 28, 44, and 76 TLPs at
  64, 128, and 256 bits; a flush after the final TLP stalls nothing).
- **Latency**: an output beat is valid the cycle after the input beat that
  completes it. The last output beat is valid the cycle after the last
  input beat, or two cycles after it when a flush cycle is needed (measured
  for `L = 1` to `2N+1` with both header sizes).
- **Buffering**: a two-entry output buffer. `s_tlp_tready` is low exactly
  when the buffer is full or a flush cycle is pending; it depends only on
  internal state. All outputs are driven from registers.

## Reset

Reset discards any TLP in progress and any buffered output beats. The input
must restart at a TLP boundary after reset, so the upstream block must be
reset with this one. `m_tlp_tvalid` is low while reset is asserted.

## Integration notes

- The upstream block must deliver only TLPs that passed data-link layer
  checks (LCRC, sequence number), and must drop nullified TLPs. DLLPs are not
  part of this stream.
- Hard IP user interfaces often present header DWs in the specification's
  bit numbering rather than link byte order; such an interface needs a
  per-DW byte swap of the header (and, if its payload byte order differs, the
  payload) before this block.
- `m_tlp_hdr` is wide and constant per TLP. A consumer that needs it after
  the last beat should register it at the first beat.

## Verification summary

Class-based testbench with an independent reference model and scoreboard, a
reusable TLP stream checker bound to both ports, block assertions (sideband
constant within a TLP, payload count against Length, reset, buffer and flush
rules), and functional coverage. Ten tests run on four configurations (64-,
128-, and 256-bit streams, and 64-bit with the optional checks disabled), and
26 injected RTL bugs are all detected. Evidence and limits are in the
[verification report](../../../reports/pcie_tlp_rx.md).

Not covered yet: Flit Mode; a real data-link layer or hard IP upstream;
synthesis; xsim.
