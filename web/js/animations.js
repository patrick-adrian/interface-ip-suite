/**
 * Catalog animations: block dataflow diagrams and handshake waves.
 */

const WAVE_SCENARIOS = {
  write: {
    title: "Write channel",
    blurb:
      "AW and W may arrive in either order (or the same cycle). BVALID asserts the cycle after both handshakes complete.",
    cycles: 8,
    signals: [
      { name: "AWVALID", values: [0, 1, 1, 0, 0, 0, 0, 0] },
      { name: "AWREADY", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "WVALID", values: [0, 0, 1, 0, 0, 0, 0, 0] },
      { name: "WREADY", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "BVALID", values: [0, 0, 0, 1, 0, 0, 0, 0] },
      { name: "BREADY", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "reg_wr_o", values: [0, 0, 0, 1, 0, 0, 0, 0], accent: true },
    ],
    markers: [
      { cycle: 1, label: "AW hs" },
      { cycle: 2, label: "W hs" },
      { cycle: 3, label: "B + pulse" },
    ],
  },
  read: {
    title: "Read channel",
    blurb:
      "AR handshake accepts the address; RVALID returns data the next cycle with RRESP and a reg_rd_o pulse on OKAY.",
    cycles: 7,
    signals: [
      { name: "ARVALID", values: [0, 1, 0, 0, 0, 0, 0] },
      { name: "ARREADY", values: [1, 1, 1, 1, 1, 1, 1] },
      { name: "RVALID", values: [0, 0, 1, 0, 0, 0, 0] },
      { name: "RREADY", values: [1, 1, 1, 1, 1, 1, 1] },
      { name: "reg_rd_o", values: [0, 0, 1, 0, 0, 0, 0], accent: true },
    ],
    markers: [
      { cycle: 1, label: "AR hs" },
      { cycle: 2, label: "R + pulse" },
    ],
  },
  concurrent: {
    title: "Concurrent R/W",
    blurb:
      "One write and one read complete per cycle while BREADY and RREADY stay high - independent address/data channels.",
    cycles: 8,
    signals: [
      { name: "AWVALID", values: [1, 1, 1, 0, 0, 0, 0, 0] },
      { name: "AWREADY", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "WVALID", values: [1, 1, 1, 0, 0, 0, 0, 0] },
      { name: "WREADY", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "ARVALID", values: [1, 1, 1, 0, 0, 0, 0, 0] },
      { name: "ARREADY", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "BVALID", values: [0, 1, 1, 1, 0, 0, 0, 0] },
      { name: "RVALID", values: [0, 1, 1, 1, 0, 0, 0, 0] },
      { name: "reg_wr_o", values: [0, 1, 1, 1, 0, 0, 0, 0], accent: true },
      { name: "reg_rd_o", values: [0, 1, 1, 1, 0, 0, 0, 0], accent: true },
    ],
    markers: [
      { cycle: 0, label: "issue" },
      { cycle: 1, label: "pipe" },
      { cycle: 3, label: "drain" },
    ],
  },
  backpressure: {
    title: "Backpressure",
    blurb:
      "BREADY held low keeps BVALID asserted; the next write is accepted only after the response channel drains (depth 2).",
    cycles: 10,
    signals: [
      { name: "AWVALID", values: [1, 1, 0, 0, 0, 1, 0, 0, 0, 0] },
      { name: "AWREADY", values: [1, 1, 0, 0, 0, 1, 1, 1, 1, 1] },
      { name: "WVALID", values: [1, 1, 0, 0, 0, 1, 0, 0, 0, 0] },
      { name: "WREADY", values: [1, 1, 0, 0, 0, 1, 1, 1, 1, 1] },
      { name: "BVALID", values: [0, 1, 1, 1, 0, 0, 1, 0, 0, 0] },
      { name: "BREADY", values: [0, 0, 0, 1, 1, 1, 1, 1, 1, 1] },
      { name: "reg_wr_o", values: [0, 1, 0, 0, 0, 0, 1, 0, 0, 0], accent: true },
    ],
    markers: [
      { cycle: 1, label: "B held" },
      { cycle: 3, label: "B hs" },
      { cycle: 6, label: "2nd B" },
    ],
  },
  "pcie-rx-flush": {
    title: "Flush cycle",
    blurb:
      "64-bit stream. TLP A is a 3-DW MWr with 3 payload DWs: its last payload DW needs one extra output beat, so s_tready drops for one flush cycle. TLP B is a 4-DW MRd and leaves as one empty beat.",
    cycles: 8,
    signals: [
      { name: "s_tvalid", values: [1, 1, 1, 1, 1, 1, 0, 0] },
      { name: "s_tready", values: [1, 1, 1, 0, 1, 1, 1, 1] },
      { name: "s_tlast", values: [0, 0, 1, 0, 0, 1, 0, 0] },
      { name: "flush", values: [0, 0, 0, 1, 0, 0, 0, 0], accent: true },
      { name: "m_tvalid", values: [0, 0, 0, 1, 1, 0, 1, 0] },
      { name: "m_tready", values: [1, 1, 1, 1, 1, 1, 1, 1] },
      { name: "m_tlast", values: [0, 0, 0, 0, 1, 0, 1, 0] },
    ],
    markers: [
      { cycle: 2, label: "A last in" },
      { cycle: 3, label: "flush" },
      { cycle: 4, label: "A last out" },
      { cycle: 6, label: "B empty" },
    ],
  },
  "pcie-rx-backpressure": {
    title: "Backpressure",
    blurb:
      "m_tready low: the two-entry output buffer fills, then s_tready drops until the consumer drains it. 4-DW MWr with 8 payload DWs on a 64-bit stream.",
    cycles: 10,
    signals: [
      { name: "s_tvalid", values: [1, 1, 1, 1, 1, 1, 1, 1, 1, 0] },
      { name: "s_tready", values: [1, 1, 1, 1, 0, 0, 0, 1, 1, 1] },
      { name: "s_tlast", values: [0, 0, 0, 0, 0, 0, 0, 0, 1, 0] },
      { name: "m_tvalid", values: [0, 0, 0, 1, 1, 1, 1, 1, 1, 1] },
      { name: "m_tready", values: [1, 1, 0, 0, 0, 0, 1, 1, 1, 1] },
      { name: "m_tlast", values: [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] },
    ],
    markers: [
      { cycle: 2, label: "ready low" },
      { cycle: 4, label: "full" },
      { cycle: 6, label: "drain" },
      { cycle: 9, label: "last" },
    ],
  },
};

/**
 * Layout: Manager (outside left) <-> axil_regbank shell (center) <-> HW (outside right).
 * Title band at top of the shell keeps the IP name clear of inner nodes.
 */
const AXIL_SHELL = { x: 140, y: 36, w: 380, h: 268, label: "axil_regbank", sub: "AXI4-Lite subordinate IP" };

const AXIL_NODES = {
  mgr: { x: 12, y: 148, w: 100, h: 52, label: "AXI manager", outside: true },
  aw: { x: 160, y: 92, w: 64, h: 32, label: "AW" },
  w: { x: 160, y: 136, w: 64, h: 32, label: "W" },
  ar: { x: 160, y: 188, w: 64, h: 32, label: "AR" },
  b: { x: 160, y: 244, w: 64, h: 32, label: "B" },
  r: { x: 240, y: 244, w: 64, h: 32, label: "R" },
  decode: { x: 268, y: 132, w: 88, h: 48, label: "Decode" },
  regs: { x: 388, y: 108, w: 112, h: 108, label: "Reg file", labelY: 22 },
  hw: { x: 548, y: 148, w: 104, h: 52, label: "SoC / HW", outside: true },
};

const AXIL_EDGES = [
  { id: "e-mgr-aw", d: "M112 160 C128 160, 140 108, 160 108" },
  { id: "e-mgr-w", d: "M112 168 L160 152" },
  { id: "e-mgr-ar", d: "M112 184 C128 184, 140 204, 160 204" },
  { id: "e-aw-dec", d: "M224 108 L268 146" },
  { id: "e-w-dec", d: "M224 152 L268 156" },
  { id: "e-ar-dec", d: "M224 204 L268 170" },
  { id: "e-dec-regs", d: "M356 156 L388 156" },
  { id: "e-regs-hw", d: "M500 160 L548 168" },
  { id: "e-regs-b", d: "M410 216 C360 236, 240 252, 224 260" },
  { id: "e-regs-r", d: "M430 216 C390 236, 320 252, 304 260" },
  { id: "e-b-mgr", d: "M160 260 C112 260, 96 220, 62 186" },
  { id: "e-r-mgr", d: "M240 276 C160 288, 96 230, 62 186" },
];

function axilExtra(activeNodes) {
  if (!activeNodes.has("regs")) return "";
  return `<g class="block-regs-slots">
    <rect x="398" y="140" width="42" height="18" rx="3" class="slot" /><text x="419" y="153" text-anchor="middle" class="slot-t">RW</text>
    <rect x="448" y="140" width="42" height="18" rx="3" class="slot" /><text x="469" y="153" text-anchor="middle" class="slot-t">RW</text>
    <rect x="398" y="168" width="42" height="18" rx="3" class="slot mixed" /><text x="419" y="181" text-anchor="middle" class="slot-t">MIX</text>
    <rect x="448" y="168" width="42" height="18" rx="3" class="slot ro" /><text x="469" y="181" text-anchor="middle" class="slot-t">RO</text>
  </g>`;
}

/**
 * Layout: link side (outside left) -> pcie_tlp_rx shell -> transaction-layer consumer (outside right).
 * Top row is the header path, bottom row the payload path.
 */
const PCIE_RX_SHELL = { x: 140, y: 36, w: 380, h: 268, label: "pcie_tlp_rx", sub: "PCIe TLP receive parser" };

const PCIE_RX_NODES = {
  dll: { x: 12, y: 148, w: 104, h: 52, label: "DLL / hard IP", outside: true },
  hdr: { x: 160, y: 88, w: 96, h: 34, label: "Header" },
  decode: { x: 268, y: 88, w: 100, h: 34, label: "Fmt/Type" },
  checks: { x: 380, y: 88, w: 124, h: 34, label: "Malformed checks" },
  realign: { x: 160, y: 200, w: 96, h: 40, label: "Realign" },
  hold: { x: 268, y: 200, w: 100, h: 40, label: "Hold / flush" },
  fifo: { x: 396, y: 176, w: 108, h: 84, label: "Out buffer ×2", labelY: 18 },
  out: { x: 548, y: 148, w: 108, h: 52, label: "TL consumer", outside: true },
  mps: { x: 548, y: 52, w: 108, h: 40, label: "Max_Payload", outside: true },
};

const PCIE_RX_EDGES = [
  { id: "e-in-hdr", d: "M116 166 C136 166, 140 105, 160 105" },
  { id: "e-in-realign", d: "M116 184 C136 184, 140 220, 160 220" },
  { id: "e-hdr-dec", d: "M256 105 L268 105" },
  { id: "e-dec-chk", d: "M368 105 L380 105" },
  { id: "e-mps-chk", d: "M548 72 C526 72, 524 105, 504 105" },
  { id: "e-dec-realign", d: "M318 122 C318 166, 208 160, 208 200" },
  { id: "e-realign-hold", d: "M256 220 L268 220" },
  { id: "e-hold-fifo", d: "M368 220 L396 220" },
  { id: "e-realign-fifo", d: "M208 240 C208 262, 370 262, 396 248" },
  { id: "e-chk-fifo", d: "M450 122 L450 176" },
  { id: "e-fifo-out", d: "M504 218 C526 218, 528 174, 548 174" },
  { id: "e-stall", d: "M450 260 L450 312 L64 312 L64 200" },
];

function pcieRxExtra(activeNodes) {
  if (!activeNodes.has("fifo")) return "";
  return `<g class="block-regs-slots">
    <rect x="410" y="204" width="80" height="18" rx="3" class="slot" /><text x="450" y="217" text-anchor="middle" class="slot-t">beat · sideband</text>
    <rect x="410" y="230" width="80" height="18" rx="3" class="slot" /><text x="450" y="243" text-anchor="middle" class="slot-t">beat · sideband</text>
  </g>`;
}

const DIAGRAMS = {
  axil: {
    shell: AXIL_SHELL,
    nodes: AXIL_NODES,
    edges: AXIL_EDGES,
    warnNodes: ["b", "r", "decode"],
    extra: axilExtra,
  },
  pcie_rx: {
    shell: PCIE_RX_SHELL,
    nodes: PCIE_RX_NODES,
    edges: PCIE_RX_EDGES,
    warnNodes: ["checks", "fifo", "out"],
    extra: pcieRxExtra,
  },
};

const BLOCK_SCENARIOS = {
  "block-overview": {
    title: "Block overview",
    blurb:
      "The dashed box is the axil_regbank IP. An AXI manager talks to it on the left; SoC hardware sees registers on the right.",
    steps: [
      {
        label: "The IP",
        caption: "Everything inside the dashed box is axil_regbank: AXI ports, decode, and the register file.",
        nodes: ["decode", "regs", "aw", "w", "ar", "b", "r"],
        edges: [],
        highlightIp: true,
      },
      {
        label: "Neighbors",
        caption: "Outside the IP: an AXI manager on the bus, and SoC logic on the hardware-side ports.",
        nodes: ["mgr", "hw", "decode", "regs"],
        edges: ["e-regs-hw"],
      },
      {
        label: "Write path",
        caption: "Manager write (AW/W) enters the IP, hits decode and the reg file, then B returns.",
        nodes: ["mgr", "aw", "w", "decode", "regs", "b", "hw"],
        edges: ["e-mgr-aw", "e-mgr-w", "e-aw-dec", "e-w-dec", "e-dec-regs", "e-regs-b", "e-b-mgr", "e-regs-hw"],
      },
      {
        label: "Read path",
        caption: "Manager read (AR) enters the IP; R returns reg_q_o from inside the regbank.",
        nodes: ["mgr", "ar", "decode", "regs", "r", "hw"],
        edges: ["e-mgr-ar", "e-ar-dec", "e-dec-regs", "e-regs-r", "e-r-mgr", "e-regs-hw"],
      },
    ],
  },
  "block-write": {
    title: "Write path",
    blurb:
      "Traffic crosses into axil_regbank on AW/W. Inside the IP, decode updates the reg file; B and reg_wr_o leave the block.",
    steps: [
      {
        label: "Idle",
        caption: "axil_regbank is ready on AW and W.",
        nodes: ["mgr", "aw", "w", "decode", "regs", "b"],
        edges: [],
      },
      {
        label: "AW",
        caption: "Write address enters the IP (AWVALID & AWREADY).",
        nodes: ["mgr", "aw", "decode"],
        edges: ["e-mgr-aw", "e-aw-dec"],
      },
      {
        label: "W",
        caption: "Write data and strobes enter the IP (WVALID & WREADY).",
        nodes: ["mgr", "w", "decode"],
        edges: ["e-mgr-w", "e-w-dec"],
      },
      {
        label: "Decode",
        caption: "Inside axil_regbank: word address maps to a register index.",
        nodes: ["decode", "regs"],
        edges: ["e-dec-regs"],
      },
      {
        label: "Update",
        caption: "Reg file updates; RO bits still follow reg_hw_i from outside the IP.",
        nodes: ["regs", "hw"],
        edges: ["e-regs-hw"],
      },
      {
        label: "Response",
        caption: "B leaves axil_regbank toward the manager; reg_wr_o pulses on the HW side.",
        nodes: ["regs", "b", "mgr", "hw"],
        edges: ["e-regs-b", "e-b-mgr", "e-regs-hw"],
      },
    ],
  },
  "block-read": {
    title: "Read path",
    blurb:
      "AR enters axil_regbank; the next cycle R leaves with the value from the IP's register file.",
    steps: [
      {
        label: "Idle",
        caption: "axil_regbank is ready on AR.",
        nodes: ["mgr", "ar", "decode", "regs", "r"],
        edges: [],
      },
      {
        label: "AR",
        caption: "Read address enters the IP (ARVALID & ARREADY).",
        nodes: ["mgr", "ar", "decode"],
        edges: ["e-mgr-ar", "e-ar-dec"],
      },
      {
        label: "Decode",
        caption: "Inside the IP: word address picks a register (or marks unmapped).",
        nodes: ["decode", "regs"],
        edges: ["e-dec-regs"],
      },
      {
        label: "Sample",
        caption: "Reg file builds reg_q_o from stored bits and reg_hw_i.",
        nodes: ["regs", "hw"],
        edges: ["e-regs-hw"],
      },
      {
        label: "Response",
        caption: "R leaves axil_regbank; reg_rd_o pulses on OKAY.",
        nodes: ["regs", "r", "mgr", "hw"],
        edges: ["e-regs-r", "e-r-mgr", "e-regs-hw"],
      },
    ],
  },
  "block-decode": {
    title: "Address decode",
    blurb:
      "Decode lives inside axil_regbank. Mapped indices hit the reg file; past NUM_REGS returns SLVERR with no side effects.",
    steps: [
      {
        label: "Address in",
        caption: "Manager address crosses into the IP on AW or AR.",
        nodes: ["mgr", "aw", "ar", "decode"],
        edges: ["e-mgr-aw", "e-mgr-ar", "e-aw-dec", "e-ar-dec"],
      },
      {
        label: "Word index",
        caption: "Inside axil_regbank: drop byte-offset bits to get the word index.",
        nodes: ["decode"],
        edges: [],
      },
      {
        label: "Mapped",
        caption: "index < NUM_REGS: access the reg file inside the IP, respond OKAY.",
        nodes: ["decode", "regs", "hw"],
        edges: ["e-dec-regs", "e-regs-hw"],
      },
      {
        label: "Unmapped",
        caption: "index >= NUM_REGS: SLVERR out of the IP; no register or HW-side pulse.",
        nodes: ["decode", "b", "r", "mgr"],
        edges: ["e-regs-b", "e-regs-r", "e-b-mgr", "e-r-mgr"],
        warn: true,
      },
    ],
  },
  "pcie-rx-overview": {
    title: "Block overview",
    diagram: "pcie_rx",
    blurb:
      "The dashed box is pcie_tlp_rx. TLPs arrive from the link side on the left; parsed TLPs leave for the transaction-layer consumer on the right.",
    steps: [
      {
        label: "The IP",
        caption:
          "Inside pcie_tlp_rx: header capture, Fmt/Type decode, the Malformed TLP checks, payload realignment, and a two-entry output buffer.",
        nodes: ["hdr", "decode", "checks", "realign", "hold", "fifo"],
        edges: [],
        highlightIp: true,
      },
      {
        label: "Neighbors",
        caption:
          "A data-link layer or PCIe hard IP sends TLPs as a 64-, 128-, or 256-bit stream. The consumer receives the payload with the header as sideband. Max_Payload_Size comes from the Device Control register.",
        nodes: ["dll", "out", "mps"],
        edges: [],
      },
      {
        label: "Header path",
        caption:
          "Header DWs are captured from the first beats, Fmt/Type decodes to one of 18 TLP kinds, and the size, Max_Payload_Size, and optional request-field checks run.",
        nodes: ["dll", "hdr", "decode", "checks", "mps"],
        edges: ["e-in-hdr", "e-hdr-dec", "e-dec-chk", "e-mps-chk"],
      },
      {
        label: "Payload path",
        caption:
          "Payload DWs are realigned to lane 0 and written to the output buffer with the header, kind, and error code. The digest is stripped.",
        nodes: ["dll", "decode", "realign", "hold", "fifo", "out"],
        edges: ["e-in-realign", "e-dec-realign", "e-realign-fifo", "e-realign-hold", "e-hold-fifo", "e-chk-fifo", "e-fifo-out"],
      },
    ],
  },
  "pcie-rx-realign": {
    title: "Payload realign",
    diagram: "pcie_rx",
    blurb:
      "64-bit stream (2 DW lanes), 3-DW MWr with Length 3. The payload starts in lane 1, so each output beat takes lane 1 of one input beat and lane 0 of the next.",
    steps: [
      {
        label: "Beat 0",
        caption: "Beat 0 carries header DW0 and DW1.",
        nodes: ["dll", "hdr"],
        edges: ["e-in-hdr"],
        lanes: ["in", "H0", "H1"],
      },
      {
        label: "Beat 1",
        caption:
          "Beat 1 completes the header; Fmt/Type and Length are known. P0 sits in lane 1 and is kept until the next beat supplies the other half of its output beat.",
        nodes: ["dll", "hdr", "decode", "realign"],
        edges: ["e-in-hdr", "e-hdr-dec", "e-in-realign", "e-dec-realign"],
        lanes: ["in", "H2", "P0"],
      },
      {
        label: "Beat 2 (last)",
        caption:
          "Beat 2 ends the TLP. Lane 1 of the previous beat and lane 0 of this one form output beat {P0, P1}, valid the next cycle.",
        nodes: ["dll", "realign", "fifo", "out"],
        edges: ["e-in-realign", "e-realign-fifo", "e-fifo-out"],
        lanes: ["in", "P1", "P2", "out", "P0", "P1"],
      },
      {
        label: "Flush cycle",
        caption:
          "P2, in lane 1 of the last beat, needs one more output beat. s_tlp_tready drops for this one cycle while P2 leaves as the last beat with the final error code.",
        nodes: ["dll", "realign", "hold", "fifo", "out"],
        edges: ["e-realign-hold", "e-hold-fifo", "e-fifo-out", "e-stall"],
        lanes: ["out", "P2", "last"],
      },
      {
        label: "Hold register",
        caption:
          "When the last payload beat is complete before the TLP ends (for example a 4-DW header with a digest in the next beat), it waits in the hold register until tlast, because its error code depends on the TLP size.",
        nodes: ["realign", "hold", "fifo"],
        edges: ["e-realign-hold", "e-hold-fifo"],
      },
    ],
  },
  "pcie-rx-errors": {
    title: "Malformed TLP",
    diagram: "pcie_rx",
    blurb:
      "Cut-through: payload leaves before the TLP ends, so the verdict travels on the last output beat and the consumer discards a TLP that fails.",
    steps: [
      {
        label: "Header",
        caption:
          "Fmt/Type and the header-only rules (Max_Payload_Size, and with CHECK_OPTIONAL the I/O, Configuration, byte-enable, and 4-KB rules) are evaluated as soon as the header is in.",
        nodes: ["dll", "hdr", "decode", "checks", "mps"],
        edges: ["e-in-hdr", "e-hdr-dec", "e-dec-chk", "e-mps-chk"],
      },
      {
        label: "Cut-through",
        caption: "Payload beats are forwarded while the TLP is still arriving; m_tlp_err is only meaningful on the last beat.",
        nodes: ["dll", "realign", "fifo", "out"],
        edges: ["e-in-realign", "e-realign-fifo", "e-fifo-out"],
      },
      {
        label: "Last beat",
        caption:
          "At tlast the TLP size is known. Truncation, a Length or digest mismatch, or any other rule broken sets m_tlp_err on the last beat; the lowest error code wins.",
        nodes: ["checks", "fifo", "out"],
        edges: ["e-chk-fifo", "e-fifo-out"],
        warn: true,
      },
      {
        label: "Discard",
        caption:
          "The consumer drops the TLP and reports it as Malformed. A TLP Prefix or an undefined Fmt/Type arrives as a single empty beat with its error code.",
        nodes: ["out"],
        edges: [],
        warn: true,
      },
    ],
  },
};

const ROW_H = 28;
const LABEL_W = 96;
const PAD_Y = 28;
const CYCLE_W = 56;

export function getAnimationMeta(id) {
  if (BLOCK_SCENARIOS[id]) return { kind: "block", scenario: BLOCK_SCENARIOS[id] };
  if (WAVE_SCENARIOS[id]) return { kind: "wave", scenario: WAVE_SCENARIOS[id] };
  return null;
}


function pathForTrace(values, x0, yMid, cycleW, amp) {
  if (!values.length) return "";
  const parts = [];
  let x = x0;
  let y = values[0] ? yMid - amp : yMid + amp;
  parts.push(`M ${x} ${y}`);
  for (let i = 0; i < values.length; i++) {
    const next = values[i] ? yMid - amp : yMid + amp;
    const xEnd = x0 + (i + 1) * cycleW;
    if (next !== y) {
      parts.push(`L ${x} ${next}`);
      y = next;
    }
    parts.push(`L ${xEnd} ${y}`);
    x = xEnd;
  }
  return parts.join(" ");
}

function buildWaveSvg(scenario, cursor) {
  const n = scenario.cycles;
  const signals = scenario.signals;
  const width = LABEL_W + n * CYCLE_W + 24;
  const height = PAD_Y + signals.length * ROW_H + 36;
  const amp = 8;

  const grid = [];
  for (let c = 0; c <= n; c++) {
    const x = LABEL_W + c * CYCLE_W;
    grid.push(
      `<line class="wave-grid" x1="${x}" y1="${PAD_Y - 8}" x2="${x}" y2="${height - 28}" />`
    );
    if (c < n) {
      grid.push(
        `<text class="wave-cycle" x="${x + CYCLE_W / 2}" y="${height - 10}" text-anchor="middle">${c}</text>`
      );
    }
  }

  const markerEls = (scenario.markers ?? [])
    .map((m) => {
      const x = LABEL_W + m.cycle * CYCLE_W + CYCLE_W / 2;
      return `<g class="wave-marker">
        <line x1="${x}" y1="${PAD_Y - 18}" x2="${x}" y2="${height - 28}" />
        <text x="${x}" y="${PAD_Y - 22}" text-anchor="middle">${m.label}</text>
      </g>`;
    })
    .join("");

  const rows = signals
    .map((sig, i) => {
      const yMid = PAD_Y + i * ROW_H + ROW_H / 2;
      const d = pathForTrace(sig.values, LABEL_W, yMid, CYCLE_W, amp);
      const cls = sig.accent ? "wave-trace is-accent" : "wave-trace";
      return `<g>
        <text class="wave-label" x="${LABEL_W - 10}" y="${yMid + 4}" text-anchor="end">${sig.name}</text>
        <path class="${cls}" d="${d}" />
      </g>`;
    })
    .join("");

  const cursorX = LABEL_W + Math.min(cursor, n - 1) * CYCLE_W + CYCLE_W / 2;
  const cursorEl = `<line class="wave-cursor" x1="${cursorX}" y1="${PAD_Y - 8}" x2="${cursorX}" y2="${height - 28}" />`;

  return `<svg class="wave-svg" viewBox="0 0 ${width} ${height}" role="img" aria-label="${scenario.title} waveform">
    ${grid.join("")}
    ${markerEls}
    ${rows}
    ${cursorEl}
  </svg>`;
}

function signalSnapshot(scenario, cycle) {
  return scenario.signals
    .map((s) => {
      const v = s.values[cycle] ?? 0;
      const on = v === 1 ? "is-high" : "";
      const accent = s.accent ? "is-accent" : "";
      return `<li class="wave-chip ${on} ${accent}"><span class="nm">${s.name}</span><span class="vl">${v}</span></li>`;
    })
    .join("");
}

// Row of DW chips inside the bottom of the shell; "in"/"out" start a group.
function laneChips(lanes, shell) {
  if (!lanes?.length) return "";
  let x = shell.x + 20;
  const y = shell.y + shell.h - 32;
  const parts = [];
  for (const t of lanes) {
    const tag = t === "in" || t === "out";
    const w = tag ? 26 : Math.max(26, t.length * 6 + 12);
    if (tag && parts.length) x += 10;
    parts.push(
      tag
        ? `<text class="lane-tag" x="${x}" y="${y + 13}">${t}</text>`
        : `<rect class="lane-chip" x="${x}" y="${y}" width="${w}" height="18" rx="3" /><text class="lane-chip-t" x="${x + w / 2}" y="${y + 13}" text-anchor="middle">${t}</text>`
    );
    x += w + 4;
  }
  return `<g class="block-lanes">${parts.join("")}</g>`;
}

function buildBlockSvg(step, diagram) {
  const { shell, nodes: diagramNodes, edges: diagramEdges } = diagram;
  const activeNodes = new Set(step.nodes ?? []);
  const activeEdges = new Set(step.edges ?? []);
  const warn = Boolean(step.warn);
  const highlightIp = Boolean(step.highlightIp);

  const shellBody = `<g class="block-ip-shell${highlightIp ? " is-on" : ""}">
    <rect x="${shell.x}" y="${shell.y}" width="${shell.w}" height="${shell.h}" rx="12" />
  </g>`;

  const shellLabel = `<g class="block-ip-chrome">
    <rect class="block-ip-band" x="${shell.x + 1}" y="${shell.y + 1}" width="${shell.w - 2}" height="42" rx="11" />
    <text class="block-ip-label" x="${shell.x + 14}" y="${shell.y + 19}">${shell.label}</text>
    <text class="block-ip-sub" x="${shell.x + 14}" y="${shell.y + 35}">${shell.sub}</text>
  </g>`;

  const edges = diagramEdges
    .map((e) => {
      const on = activeEdges.has(e.id);
      return `<path class="block-edge${on ? " is-on" : ""}${warn && on ? " is-warn" : ""}" d="${e.d}" data-edge="${e.id}" />`;
    })
    .join("");

  const nodes = Object.entries(diagramNodes)
    .map(([id, n]) => {
      const on = activeNodes.has(id);
      const cx = n.x + n.w / 2;
      const ty = n.labelY != null ? n.y + n.labelY : n.y + n.h / 2 + 4;
      const outside = n.outside ? " is-outside" : "";
      const warnCls = warn && on && diagram.warnNodes.includes(id) ? " is-warn" : "";
      return `<g class="block-node${on ? " is-on" : ""}${outside}${warnCls}" data-node="${id}">
        <rect x="${n.x}" y="${n.y}" width="${n.w}" height="${n.h}" rx="8" />
        <text x="${cx}" y="${ty}" text-anchor="middle">${n.label}</text>
      </g>`;
    })
    .join("");

  return `<svg class="block-svg" viewBox="0 0 668 320" role="img" aria-label="${step.label}: ${shell.label} block diagram">
    <text class="block-title" x="12" y="22">${step.label}</text>
    ${shellBody}
    ${edges}
    ${nodes}
    ${diagram.extra(activeNodes)}
    ${laneChips(step.lanes, shell)}
    ${shellLabel}
  </svg>`;
}

function mountWaveAnimation(root, scenarioId) {
  const scenario = WAVE_SCENARIOS[scenarioId];
  if (!root) return () => {};
  if (!scenario) {
    root.innerHTML = `<p class="err">Unknown wave animation: ${scenarioId}</p>`;
    return () => {};
  }

  let cycle = 0;
  let playing = true;
  let timer = null;
  const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  root.innerHTML = `
    <div class="wave-player">
      <p class="wave-blurb">${scenario.blurb}</p>
      <div class="wave-toolbar">
        <button type="button" class="btn btn-secondary btn-md" data-act="toggle">${reduced ? "Step" : "Pause"}</button>
        <button type="button" class="btn btn-secondary btn-md" data-act="reset">Reset</button>
        <span class="wave-cycle-label">Cycle <strong data-cycle>0</strong> / ${scenario.cycles - 1}</span>
      </div>
      <div class="wave-frame" data-frame></div>
      <ul class="wave-chips" data-chips></ul>
    </div>
  `;

  const frame = root.querySelector("[data-frame]");
  const chips = root.querySelector("[data-chips]");
  const cycleEl = root.querySelector("[data-cycle]");
  const toggleBtn = root.querySelector('[data-act="toggle"]');

  function paint() {
    frame.innerHTML = buildWaveSvg(scenario, cycle);
    chips.innerHTML = signalSnapshot(scenario, cycle);
    cycleEl.textContent = String(cycle);
  }

  function stop() {
    if (timer) {
      clearInterval(timer);
      timer = null;
    }
    playing = false;
    toggleBtn.textContent = "Play";
  }

  function start() {
    if (reduced) return;
    stop();
    playing = true;
    toggleBtn.textContent = "Pause";
    timer = setInterval(() => {
      cycle = (cycle + 1) % scenario.cycles;
      paint();
    }, 700);
  }

  toggleBtn.addEventListener("click", () => {
    if (reduced) {
      cycle = (cycle + 1) % scenario.cycles;
      paint();
      return;
    }
    if (playing && timer) {
      stop();
      return;
    }
    start();
  });

  root.querySelector('[data-act="reset"]').addEventListener("click", () => {
    cycle = 0;
    paint();
    if (!reduced) start();
  });

  paint();
  if (!reduced) start();
  else toggleBtn.textContent = "Step";

  return () => stop();
}

function mountBlockAnimation(root, scenarioId) {
  const scenario = BLOCK_SCENARIOS[scenarioId];
  if (!root) return () => {};
  if (!scenario) {
    root.innerHTML = `<p class="err">Unknown block animation: ${scenarioId}</p>`;
    return () => {};
  }

  const diagram = DIAGRAMS[scenario.diagram ?? "axil"];
  let step = 0;
  let playing = true;
  let timer = null;
  const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const n = scenario.steps.length;

  root.innerHTML = `
    <div class="block-player">
      <p class="wave-blurb">${scenario.blurb}</p>
      <div class="wave-toolbar">
        <button type="button" class="btn btn-secondary btn-md" data-act="toggle">${reduced ? "Step" : "Pause"}</button>
        <button type="button" class="btn btn-secondary btn-md" data-act="reset">Reset</button>
        <span class="wave-cycle-label">Step <strong data-step>1</strong> / ${n}</span>
      </div>
      <div class="block-frame" data-frame></div>
      <p class="block-caption" data-caption></p>
      <ol class="block-steps" data-steps>
        ${scenario.steps.map((s, i) => `<li data-i="${i}">${s.label}</li>`).join("")}
      </ol>
    </div>
  `;

  const frame = root.querySelector("[data-frame]");
  const caption = root.querySelector("[data-caption]");
  const stepEl = root.querySelector("[data-step]");
  const stepsList = root.querySelector("[data-steps]");
  const toggleBtn = root.querySelector('[data-act="toggle"]');

  function paint() {
    const s = scenario.steps[step];
    frame.innerHTML = buildBlockSvg(s, diagram);
    caption.textContent = s.caption;
    stepEl.textContent = String(step + 1);
    stepsList.querySelectorAll("li").forEach((li) => {
      li.classList.toggle("is-current", Number(li.dataset.i) === step);
    });
  }

  function stop() {
    if (timer) {
      clearInterval(timer);
      timer = null;
    }
    playing = false;
    toggleBtn.textContent = "Play";
  }

  function start() {
    if (reduced) return;
    stop();
    playing = true;
    toggleBtn.textContent = "Pause";
    timer = setInterval(() => {
      step = (step + 1) % n;
      paint();
    }, 1400);
  }

  toggleBtn.addEventListener("click", () => {
    if (reduced) {
      step = (step + 1) % n;
      paint();
      return;
    }
    if (playing && timer) {
      stop();
      return;
    }
    start();
  });

  root.querySelector('[data-act="reset"]').addEventListener("click", () => {
    step = 0;
    paint();
    if (!reduced) start();
  });

  stepsList.addEventListener("click", (e) => {
    const li = e.target.closest("li[data-i]");
    if (!li) return;
    step = Number(li.dataset.i);
    paint();
  });

  paint();
  if (!reduced) start();
  else toggleBtn.textContent = "Step";

  return () => stop();
}

/**
 * Mount a catalog animation (block or wave) into `root`.
 * Returns a dispose() function.
 */
export function mountAnimation(root, animId) {
  const meta = getAnimationMeta(animId);
  if (!meta) {
    if (root) root.innerHTML = `<p class="err">Unknown animation: ${animId}</p>`;
    return () => {};
  }
  if (meta.kind === "block") return mountBlockAnimation(root, animId);
  return mountWaveAnimation(root, animId);
}
