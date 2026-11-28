# Protocol References

Specifications each family is built against. Requirements in RTL, assertions,
and models must trace to these documents. Nothing in this repository should
encode a "requirement" that is not in the cited specification. Design
choices beyond the spec are labeled as design choices in block datasheets.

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
| PCI Express Base Specification (PCI-SIG) | to pin; initial scope expected to be Gen1/Gen2 | members | TLP/DLLP, LTSSM |
| PCI Express M.2 Specification (PCI-SIG) | reference only | members | Form factor; no RTL |
| Serial ATA specification (SATA-IO) | to pin | members | Link/transport layers, OOB |
| Serial ATA AHCI specification (Intel) | 1.3.1 (to confirm) | public | If an AHCI host controller is built |
| NVM Express Base Specification + NVMe over PCIe Transport Specification | to pin (2.x) | public (nvmexpress.org) | NVMe controller |

## HDMI (Phase 7)

| Document | Revision | Access | Notes |
|---|---|---|---|
| HDMI Specification | to pin | members (adopter agreement) | Not publicly available; only publicly documented parts will be implemented unless a licensed copy is available |
| DVI 1.0 (DDWG) | 1.0 | public | TMDS encoding |
| CTA-861 | to pin | purchase | Video timings, InfoFrames |

## Future families

| Interface | Reference | Notes |
|---|---|---|
| I2C | NXP UM10204, *I2C-bus specification and user manual* (revision to pin) | public |
| SPI | No formal standard; de facto Motorola/NXP behavior | Modes documented per block |
| UART | No formal standard; 16550-compatible register model if used | Electrical (TIA-232) out of scope |
| Wishbone | Wishbone B4 (OpenCores) | public |
| APB | ARM IHI 0024 | See AMBA table |
| DDR memory controller | JEDEC JESD79-x (per DDR generation); DFI specification for the PHY interface | Controller to DFI only; the PHY is out of scope for RTL |
