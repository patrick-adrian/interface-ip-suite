/**
 * AXI4-Lite handshake wave animations for the catalog.
 * Each scenario is a list of signal traces over discrete cycles.
 */

const SCENARIOS = {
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

const ROW_H = 28;
const LABEL_W = 96;
const PAD_Y = 28;
const CYCLE_W = 56;

export function getScenario(id) {
  return SCENARIOS[id] ?? null;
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

function buildSvg(scenario, cursor) {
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

/**
 * Mount a playable wave animation into `root`.
 * Returns a dispose() function.
 */
export function mountWaveAnimation(root, scenarioId) {
  const scenario = getScenario(scenarioId);
  if (!root) return () => {};
  if (!scenario) {
    root.innerHTML = `<p class="err">Unknown animation: ${scenarioId}</p>`;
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
    frame.innerHTML = buildSvg(scenario, cycle);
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
