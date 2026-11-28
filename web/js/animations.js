/**
 * Catalog animations: block dataflow diagrams and AXI handshake waves.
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
};

/**
 * Layout: Manager (outside left) <-> axil_regbank shell (center) <-> HW (outside right).
 * Title band at top of the shell keeps the IP name clear of inner nodes.
 */
const IP_SHELL = { x: 140, y: 36, w: 380, h: 268, label: "axil_regbank" };

const BLOCK_NODES = {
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

const BLOCK_EDGES = [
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

function buildBlockSvg(step) {
  const activeNodes = new Set(step.nodes ?? []);
  const activeEdges = new Set(step.edges ?? []);
  const warn = Boolean(step.warn);
  const highlightIp = Boolean(step.highlightIp);

  const shellBody = `<g class="block-ip-shell${highlightIp ? " is-on" : ""}">
    <rect x="${IP_SHELL.x}" y="${IP_SHELL.y}" width="${IP_SHELL.w}" height="${IP_SHELL.h}" rx="12" />
  </g>`;

  const shellLabel = `<g class="block-ip-chrome">
    <rect class="block-ip-band" x="${IP_SHELL.x + 1}" y="${IP_SHELL.y + 1}" width="${IP_SHELL.w - 2}" height="42" rx="11" />
    <text class="block-ip-label" x="${IP_SHELL.x + 14}" y="${IP_SHELL.y + 19}">${IP_SHELL.label}</text>
    <text class="block-ip-sub" x="${IP_SHELL.x + 14}" y="${IP_SHELL.y + 35}">AXI4-Lite subordinate IP</text>
  </g>`;

  const edges = BLOCK_EDGES.map((e) => {
    const on = activeEdges.has(e.id);
    return `<path class="block-edge${on ? " is-on" : ""}${warn && on ? " is-warn" : ""}" d="${e.d}" data-edge="${e.id}" />`;
  }).join("");

  const nodes = Object.entries(BLOCK_NODES)
    .map(([id, n]) => {
      const on = activeNodes.has(id);
      const cx = n.x + n.w / 2;
      const ty = n.labelY != null ? n.y + n.labelY : n.y + n.h / 2 + 4;
      const outside = n.outside ? " is-outside" : "";
      const warnCls =
        warn && on && (id === "b" || id === "r" || id === "decode") ? " is-warn" : "";
      return `<g class="block-node${on ? " is-on" : ""}${outside}${warnCls}" data-node="${id}">
        <rect x="${n.x}" y="${n.y}" width="${n.w}" height="${n.h}" rx="8" />
        <text x="${cx}" y="${ty}" text-anchor="middle">${n.label}</text>
      </g>`;
    })
    .join("");

  const regsExtra = activeNodes.has("regs")
    ? `<g class="block-regs-slots">
        <rect x="398" y="140" width="42" height="18" rx="3" class="slot" /><text x="419" y="153" text-anchor="middle" class="slot-t">RW</text>
        <rect x="448" y="140" width="42" height="18" rx="3" class="slot" /><text x="469" y="153" text-anchor="middle" class="slot-t">RW</text>
        <rect x="398" y="168" width="42" height="18" rx="3" class="slot mixed" /><text x="419" y="181" text-anchor="middle" class="slot-t">MIX</text>
        <rect x="448" y="168" width="42" height="18" rx="3" class="slot ro" /><text x="469" y="181" text-anchor="middle" class="slot-t">RO</text>
      </g>`
    : "";

  return `<svg class="block-svg" viewBox="0 0 668 320" role="img" aria-label="${step.label}: axil_regbank block diagram">
    <text class="block-title" x="12" y="22">${step.label}</text>
    ${shellBody}
    ${edges}
    ${nodes}
    ${regsExtra}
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
    frame.innerHTML = buildBlockSvg(s);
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
