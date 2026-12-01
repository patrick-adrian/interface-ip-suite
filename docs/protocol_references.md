# Protocol References

Specifications each family is built against. Requirements in RTL, assertions,
and models must trace to these documents. Nothing in this repository should
encode a "requirement" that is not in the cited specification. Design
choices beyond the spec are labeled as design choices in block datasheets.
Catalog presentation order is PCIe, AXI, Ethernet, USB, HDMI, storage, JTAG,
I2C, SPI, UART; section order below still follows historical phase numbers.

Citations use **section titles**, not page or section numbers, because
numbering changes between issues. A revision marked **to pin** must be fixed,
and the document obtained, before work on that family starts. Access:
*public* (free download), *registration* (free with an account or
agreement), *members* (paid membership or adopter agreement).

## Language and methodology

| Document | Revision | Access | Notes |
|---|---|---|---|
| IEEE Std 1800, SystemVerilog | 1800-2017 (target) | registration (IEEE GET program) | A 1800-2023 revision exists; code stays within 1800-2017 for tool support |

## AMBA (Phase 1)

| Document | Revision | Access | Used by |
|---|---|---|---|
| ARM IHI 0022, *AMBA AXI and ACE Protocol Specification* | Issue H.c | registration (developer.arm.com) | AXI4, AXI4-Lite |
| ARM IHI 0051, *AMBA AXI-Stream Protocol Specification* | to pin (Issue A defines AXI4-Stream; a later issue adds AXI5-Stream) | registration | AXI4-Stream |
| ARM IHI 0024, *AMBA APB Protocol Specification* | to pin | registration | APB (future) |

Later issues of IHI 0022 exist. This implementation follows Issue H.c, and
compliance with a later issue is not claimed until it has been reviewed.

### AXI rules used so far

From IHI 0022 Issue H.c, as applied by `axil_regbank` and
`axil_protocol_checker`:

| Rule | Spec section (title) | Where checked |
|---|---|---|
| VALID held until handshake; payload stable while VALID and not READY | "Handshake process" | `vr_handshake_sva` (rule R3) |
| A source must not wait for READY before asserting VALID | "Dependencies between channel handshake signals" | Driver design; RTL READY depends only on local state |
| Write response only after both the address and the last data transfer have completed | "Dependencies between channel handshake signals" | R4 (`a_bvalid_after_aw`, `a_bvalid_after_w`) |
| Read data only after the address handshake | "Dependencies between channel handshake signals" | R5 (`a_rvalid_after_ar`) |
| VALID outputs LOW during reset; may be driven HIGH only at a rising edge after ARESETn is HIGH | "Reset" (in "Clock and reset") | R1, R2 |
| No combinational paths between input and output signals on manager and subordinate interfaces | "Clock" (in "Clock and reset") | RTL design review; READY/VALID registered or local |
| Response encodings OKAY, EXOKAY, SLVERR, DECERR | "Read and write response structure" | `axi_pkg::axi_resp_t` |
| AXI4-Lite: burst length 1, full-width data bus of 32 or 64 bits, no exclusive accesses (so no EXOKAY) | "AXI4-Lite" chapter | RTL `$fatal` on `DATA_W`; R6 (no EXOKAY) |
| AxPROT encoding (privileged, non-secure, instruction) | "Access permissions" | `axi_pkg::axi_prot_t` |

## JTAG and debug (Phase 2)

| Document | Revision | Access | Notes |
|---|---|---|---|
| IEEE Std 1149.1, *Test Access Port and Boundary-Scan Architecture* | 1149.1-2013 (to confirm) | members/purchase | TAP state machine, mandatory instructions, BSR |
| ARM Debug Interface Architecture Specification (ADIv5 / ADIv6) | to pin | registration | If an ARM-compatible DAP is built |
| RISC-V External Debug Support specification | to pin (0.13.2 and 1.0 both in use) | public | If a RISC-V DTM/DM is built |

## Ethernet (Phase 3)

| Document | Revision | Access | Notes |
|---|---|---|---|
| IEEE Std 802.3, *Ethernet* | 802.3-2022 (to confirm) | registration (IEEE GET program) | MAC frame format, MAC, MII/GMII/XGMII clauses |
| RGMII specification | v2.0 (to confirm) | public | Industry document (not IEEE) |

## USB (Phase 4)

| Document | Revision | Access | Notes |
|---|---|---|---|
| Universal Serial Bus Specification | Revision 2.0 + ECNs | public (usb.org) | USB 2.0 protocol |
| USB 3.2 Specification | to pin | public (usb.org) | SuperSpeed link/protocol |
| UTMI+ / ULPI specifications | to pin | public | USB 2.0 PHY interface (the RTL boundary) |
| PIPE specification (Intel, *PHY Interface for PCI Express, SATA, USB, DisplayPort, and USB4 Architectures*) | to pin | public | USB 3.x, PCIe, SATA PHY interface |

## PCIe and storage (Phases 5 and 6)

| Document | Revision | Access | Notes |
|---|---|---|---|
| PCI Express Base Specification (PCI-SIG) | **Revision 6.0** (6.0-1.0-PUB), Non-Flit Mode | members; obtained (local copy, not in the repository) | Transaction layer (TLP); later DLLP, LTSSM |
| PCI Express M.2 Specification (PCI-SIG) | reference only | members | Form factor; no RTL |
| Serial ATA specification (SATA-IO) | to pin | members | Link/transport layers, OOB |
| Serial ATA AHCI specification (Intel) | 1.3.1 (to confirm) | public | If an AHCI host controller is built |
| NVM Express Base Specification + NVMe over PCIe Transport Specification | to pin (2.x) | public (nvmexpress.org) | NVMe controller |

The pin was Revision 3.0 at Phase 5 start, when no copy was available. It
moved to Revision 6.0 once a copy was obtained. Revision 6.0 keeps the
earlier TLP format as **Non-Flit Mode** and adds Flit Mode, which uses a
different header format and is required only at 64 GT/s. The suite
implements Non-Flit Mode only. Flit Mode support is not claimed. Revision 7.0
exists but has not been obtained, and compliance with it is not claimed.

The PDF is PCI-SIG copyrighted and is kept outside version control, under
`docs/specs/pcie/` (git-ignored). Rules below were checked against it on
2026-12-01.

Differences from Revision 3.0 that affect the TLP format, as stated in 6.0:
DW0 bits 23 and 19 are Tag[9] and Tag[8] (T9, T8); the former Lightweight
Notification bit (DW0 bit 17) is Reserved; Fmt 010b/011b with Type 1_1011
is the Deferrable Memory Write (DMWr), where it was a Trusted Configuration
write before; Completion Status 010b is named Request Retry Status (RRS).

### PCIe rules used so far

From Revision 6.0, "Transaction Layer Specification", Non-Flit Mode, as
applied by `pcie_tlp_rx`:

| Rule | Spec section (title) | Where checked |
|---|---|---|
| Fmt and Type encodings, including DMWr; Fmt 100b is a TLP Prefix; other Fmt values are Reserved; Length 0 means 1024 DW | "Common Packet Header Fields for Non-Flit Mode" | `pcie_pkg`; `pcie_tlp_rx` decode; testbench `kinds` test against an independent table |
| Deprecated TCfgRd (Fmt 000b, Type 1_1011): a receiver that does not implement Trusted Configuration Space treats it as Malformed | "Common Packet Header Fields for Non-Flit Mode" (table footnote) | Error code 2 |
| With Extended Fmt Field Supported set, reserved Fmt/Type encodings are Malformed; with Fmt[2] clear, undefined Type values are Malformed; Reserved fields are ignored by receivers | "Handling of Received TLPs" | Error code 2 (the block assumes Extended Fmt Field Supported is set); reserved and Tag[9:8] DW0 bits set in the `optional` test |
| A Local TLP Prefix type the receiver does not support is Malformed (with Extended Fmt Field Supported set); an End-End TLP Prefix at a receiver that does not support them is Malformed | "Local TLP Prefix Processing"; "End-End TLP Prefix Processing - Non-Flit Mode" | Error code 1 |
| For TLPs with data, Length must match the payload size; in Non-Flit Mode receivers must check (Malformed TLP) | "TLPs with Data Payloads - Rules" | Error codes 3 and 5 |
| Payload must not exceed the receiver's Rx_MPS_Limit; receivers must check (Malformed TLP) | "TLPs with Data Payloads - Rules" | Error code 4 |
| TD set means a TLP Digest is present; a TD value that does not match the TLP size is a Malformed TLP; receivers without ECRC checking ignore the digest | "TLP Digest Rules - Non-Flit Mode Only" | Error code 5; digest stripped, not checked |
| I/O and Configuration Requests: TC = 0, Attr[1:0] = 0, Length = 1, Last DW BE = 0; optional, independently; TH and Attr[2] Reserved; AT = 0 but "receivers are not required or encouraged to check this" | "Memory, I/O, and Configuration Request Rules" | Error code 6 (`CHECK_OPTIONAL`); AT not checked |
| Byte enable rules for Length 1 and > 1; contiguity; QW-aligned 2-DW exception; optional | "First/Last DW Byte Enables Rules" ("Byte Enable Rules for Non-Flit Mode") | Error code 7 (`CHECK_OPTIONAL`) |
| Memory Read and DMWr Requests with TH set carry ST[7:0] in the byte-enable byte; byte enables are implied | "First/Last DW Byte Enables Rules"; "TPH Rules" | No byte-enable check for those requests |
| Memory Requests must not cross a 4-KB boundary; optional check; not needed for AtomicOps | "Memory, I/O, and Configuration Request Rules" | Error code 8 (`CHECK_OPTIONAL`) |
| Max_Payload_Size encodings 000b to 101b (128 to 4096 bytes); 110b and 111b Reserved | "Device Control Register" (in "PCI Express Capability Structure") | `cfg_max_payload_i` decode |
| Message routing in Type[2:0] (Msg, MsgD) | "Message Request Rules" | Decode only (`TLP_MSG`, `TLP_MSGD`) |

## HDMI (Phase 7)

| Document | Revision | Access | Notes |
|---|---|---|---|
| HDMI Specification | to pin | members (adopter agreement) | Not publicly available; only publicly documented parts will be implemented unless a licensed copy is available |
| DVI 1.0 (DDWG) | 1.0 | public | TMDS encoding |
| CTA-861 | to pin | purchase | Video timings, InfoFrames |

## I2C (Phase 8)

| Document | Revision | Access | Notes |
|---|---|---|---|
| NXP UM10204, *I2C-bus specification and user manual* | to pin | public | Master/subordinate timing, addressing, clock stretching, multi-master |

## SPI (Phase 9)

| Document | Revision | Access | Notes |
|---|---|---|---|
| (de facto Motorola / NXP SPI) | modes documented per block | public practice | No formal standard; CPOL/CPHA, width, and FIFO policy are design choices in the block datasheet |

## UART (Phase 10)

| Document | Revision | Access | Notes |
|---|---|---|---|
| (asynchronous serial; 16550-compatible register model if used) | documented per block | public practice | No formal protocol standard; electrical levels (TIA-232) are out of scope |

## Future families

| Interface | Reference | Notes |
|---|---|---|
| Wishbone | Wishbone B4 (OpenCores) | public |
| APB | ARM IHI 0024 | See AMBA table |
| DDR memory controller | JEDEC JESD79-x (per DDR generation); DFI specification for the PHY interface | Controller to DFI only; the PHY is out of scope for RTL |
