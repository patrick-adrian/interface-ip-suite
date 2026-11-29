import { mountAnimation } from "./animations.js";

const state = {
  catalog: null,
  family: "pcie",
  activeComponent: null,
  activeAnimId: null,
  detailTab: "source",
  view: "home",
  navScrolled: false,
  disposeAnim: null,
  overviewOpen: true,
};

async function loadJson(path) {
  const res = await fetch(path, { cache: "no-store" });
  if (!res.ok) throw new Error(`Failed to load ${path}: ${res.status}`);
  return res.json();
}

async function loadText(path) {
  const res = await fetch(path, { cache: "no-store" });
  if (!res.ok) throw new Error(`Failed to load ${path}: ${res.status}`);
  return res.text();
}

function familyMeta(id) {
  return state.catalog.families.find((f) => f.id === id) ?? { id, label: id, sourceLabel: id };
}

function isKnownFamily(id) {
  return Boolean(state.catalog?.families?.some((f) => f.id === id));
}

function componentsInFamily(family) {
  return state.catalog.components.filter((c) => c.family === family);
}

function findComponent(id) {
  return state.catalog.components.find((c) => c.id === id);
}

function familyProgress(family) {
  const items = componentsInFamily(family);
  const total = items.length;
  const verified = items.filter((c) => c.status === "active").length;
  const pct = total ? Math.round((verified / total) * 100) : 0;
  let label = "planned";
  if (verified > 0) label = "verified";
  else if (items.some((c) => c.status === "paused")) label = "paused";
  return { verified, total, pct, label };
}

function parseRoute() {
  let raw = (location.hash || "#home").replace(/^#/, "");
  const parts = raw.split("/").filter(Boolean);
  const view = parts[0] || "home";

  if (view === "catalog") {
    const fam = parts[1] && isKnownFamily(parts[1]) ? parts[1] : null;
    // Legacy #catalog/io → PCIe (first live I/O family)
    if (parts[1] === "io") {
      return { view: "catalog", family: "pcie", componentId: parts[2] || null };
    }
    return { view: "catalog", family: fam, componentId: parts[2] || null };
  }
  if (view === "connect") return { view: "connect", family: null, componentId: null };
  return { view: "home", family: null, componentId: null };
}

function updateHeaderSolid() {
  const header = document.getElementById("site-header");
  const menu = document.getElementById("mobile-menu");
  const menuOpen = menu && !menu.hidden;
  const forceSolid = state.view !== "home" || menuOpen;
  if (forceSolid) header.classList.add("is-solid");
  else if (!state.navScrolled) header.classList.remove("is-solid");
  else header.classList.add("is-solid");
}

function setView(view) {
  state.view = view;
  document.querySelectorAll(".view").forEach((el) => {
    const on = el.dataset.view === view;
    el.classList.toggle("is-active", on);
    el.hidden = !on;
  });
  document.querySelectorAll("a[data-nav]").forEach((a) => {
    const inNav = a.closest(".nav-links, .mobile-menu, .wordmark, .nav-actions");
    if (!inNav) return;
    if (a.dataset.nav === view) a.setAttribute("aria-current", "page");
    else a.removeAttribute("aria-current");
  });
  document.querySelectorAll("[data-dot]").forEach((dot) => {
    dot.hidden = dot.dataset.dot !== view;
  });
  closeMobile();
  window.scrollTo({ top: 0, behavior: "instant" in window ? "instant" : "auto" });
  updateHeaderSolid();
}

function closeMobile() {
  const menu = document.getElementById("mobile-menu");
  const toggle = document.getElementById("menu-toggle");
  menu.hidden = true;
  menu.classList.remove("is-open");
  toggle.setAttribute("aria-expanded", "false");
  toggle.setAttribute("aria-label", "Open menu");
}

function initNav() {
  const header = document.getElementById("site-header");
  const sentinel = document.getElementById("nav-sentinel");
  state.navScrolled = false;
  const observer = new IntersectionObserver(([entry]) => {
    state.navScrolled = !entry.isIntersecting;
    updateHeaderSolid();
  });
  observer.observe(sentinel);

  const toggle = document.getElementById("menu-toggle");
  const menu = document.getElementById("mobile-menu");
  toggle.addEventListener("click", () => {
    const open = menu.hidden;
    menu.hidden = !open;
    menu.classList.toggle("is-open", open);
    toggle.setAttribute("aria-expanded", String(open));
    toggle.setAttribute("aria-label", open ? "Close menu" : "Open menu");
    updateHeaderSolid();
  });

  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") {
      closeMobile();
      updateHeaderSolid();
    }
  });

  document.getElementById("component-detail").addEventListener("click", (e) => {
    const btn = e.target.closest("#subcomponent-tabs button[data-id]");
    if (!btn) return;
    location.hash = `#catalog/${state.family}/${btn.dataset.id}`;
  });

  // `toggle` does not bubble, so listen in the capture phase.
  document.getElementById("component-detail").addEventListener(
    "toggle",
    (e) => {
      if (e.target.id === "family-overview") state.overviewOpen = e.target.open;
    },
    true
  );
}

function renderFamilyRail() {
  const rail = document.getElementById("family-rail");
  rail.innerHTML = state.catalog.families
    .map((f) => {
      const { pct, label } = familyProgress(f.id);
      const current = state.family === f.id;
      return `<a
        href="#catalog/${f.id}"
        class="family-bar${label !== "verified" ? " is-planned" : ""}"
        data-family="${f.id}"
        ${current ? 'aria-current="page"' : ""}
        aria-label="${f.label}, ${pct}% ${label}"
      >
        <span class="name">${f.label}</span>
        <span class="progress">
          <span class="meta">${pct}% ${label}</span>
          <span class="progress-track" aria-hidden="true">
            <span class="progress-fill" style="width:${pct}%"></span>
          </span>
        </span>
      </a>`;
    })
    .join("");
}

function renderFamilyOverview(family, activeId) {
  const meta = familyMeta(family);
  const paragraphs = meta.overview || [];
  const blocks = componentsInFamily(family).filter((c) => c.role);
  if (!paragraphs.length && !blocks.length) return "";
  return `<details class="family-overview" id="family-overview"${state.overviewOpen ? " open" : ""}>
    <summary>
      <span class="eyebrow">Interface overview</span>
      <span class="family-overview-title">How ${escapeHtml(meta.label)} works</span>
    </summary>
    <div class="family-overview-body">
      ${paragraphs.map((p) => `<p>${escapeHtml(p)}</p>`).join("")}
      ${
        blocks.length
          ? `<h3>Blocks</h3>
      <dl class="block-roles">
        ${blocks
          .map(
            (c) => `<div${c.id === activeId ? ' class="is-current"' : ""}>
          <dt>${escapeHtml(c.shortName || c.name)}${c.status !== "active" ? ` <span class="block-status">${c.status}</span>` : ""}</dt>
          <dd>${escapeHtml(c.role)}</dd>
        </div>`
          )
          .join("")}
      </dl>`
          : ""
      }
    </div>
  </details>`;
}

function renderSubcomponentTabs(family, activeId) {
  const items = componentsInFamily(family);
  if (!items.length) return "";
  return `<div class="subcomponent-tabs" id="subcomponent-tabs" role="tablist" aria-label="Subcomponents">
    ${items
      .map((c) => {
        const label = c.shortName || c.name;
        const current = c.id === activeId;
        const planned = c.status !== "active";
        return `<button
          type="button"
          role="tab"
          data-id="${c.id}"
          class="${planned ? "is-planned" : ""}"
          aria-selected="${current}"
        >${label}</button>`;
      })
      .join("")}
  </div>`;
}

function languageForPath(path) {
  const ext = path.split(".").pop()?.toLowerCase() ?? "";
  if (["sv", "svh", "v", "vh"].includes(ext)) return "verilog";
  if (["md", "markdown"].includes(ext)) return "markdown";
  return "plaintext";
}

function paintSource(view, src, path) {
  const lang = languageForPath(path);
  const hljs = window.hljs;
  if (hljs?.getLanguage?.(lang)) {
    const { value } = hljs.highlight(src, { language: lang, ignoreIllegals: true });
    view.innerHTML = value;
    view.className = `hljs language-${lang}`;
  } else {
    view.textContent = src;
    view.className = "hljs";
  }
}

async function loadSourceFile(path) {
  const view = document.getElementById("source-view");
  if (!view) return;
  view.textContent = "Loading…";
  view.className = "hljs";
  try {
    const src = await loadText(path);
    paintSource(view, src, path);
  } catch (err) {
    view.textContent = err.message;
  }
}

async function loadReport(path) {
  const host = document.getElementById("report-view");
  if (!host) return;
  host.innerHTML = `<p class="hint" style="margin:0">Loading report…</p>`;
  try {
    const md = await loadText(path);
    const marked = window.marked;
    if (marked?.parse) {
      host.innerHTML = marked.parse(md, { gfm: true, breaks: false });
    } else {
      host.innerHTML = `<pre class="rtl-view">${escapeHtml(md)}</pre>`;
    }
  } catch (err) {
    host.innerHTML = `<p class="err">${escapeHtml(err.message)}</p>`;
  }
}

function escapeHtml(s) {
  return String(s)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

function disposeAnimation() {
  if (typeof state.disposeAnim === "function") {
    state.disposeAnim();
    state.disposeAnim = null;
  }
}

function showAnimation(id) {
  if (id) state.activeAnimId = id;
  const host = document.getElementById("anim-frame");
  const panel = document.querySelector('.detail-panel[data-panel="animation"]');
  if (!host || !state.activeAnimId) return;

  disposeAnimation();

  if (panel?.hidden) {
    host.innerHTML = `<p class="hint" style="margin:0">Switch to this tab to play the animation.</p>`;
    return;
  }

  state.disposeAnim = mountAnimation(host, state.activeAnimId);
}

async function setDetailTab(tab) {
  state.detailTab = tab;
  document.querySelectorAll("#detail-tabs button").forEach((btn) => {
    btn.setAttribute("aria-selected", String(btn.dataset.tab === tab));
  });
  document.querySelectorAll(".detail-panel").forEach((panel) => {
    panel.hidden = panel.dataset.panel !== tab;
  });
  if (tab === "animation") {
    const comp = findComponent(state.activeComponent);
    const fallback = comp?.animations?.[0]?.id;
    showAnimation(state.activeAnimId || fallback);
  } else {
    disposeAnimation();
  }
}

async function wireActivePanels(component) {
  if (component.sources?.length) {
    const select = document.getElementById("source-select");
    select?.addEventListener("change", (e) => loadSourceFile(e.target.value));
    await loadSourceFile(component.sources[0].path);
  }

  if (component.report) {
    await loadReport(component.report);
  }

  if (component.animations?.length) {
    const blockAnims = component.animations.filter((a) => (a.kind || "wave") === "block");
    const waveAnims = component.animations.filter((a) => (a.kind || "wave") === "wave");
    state.activeAnimId =
      (blockAnims[0] || waveAnims[0] || component.animations[0]).id;

    const kindTabs = document.getElementById("anim-kind-tabs");
    const tabs = document.getElementById("anim-tabs");

    function fillScenarioTabs(kind) {
      const list = kind === "block" ? blockAnims : waveAnims;
      if (!tabs || !list.length) return;
      tabs.innerHTML = list
        .map(
          (d, i) =>
            `<button type="button" role="tab" data-id="${d.id}" aria-selected="${i === 0}">${d.title}</button>`
        )
        .join("");
      showAnimation(list[0].id);
    }

    kindTabs?.addEventListener("click", (e) => {
      const btn = e.target.closest("button[data-kind]");
      if (!btn) return;
      kindTabs.querySelectorAll("button").forEach((b) => {
        b.setAttribute("aria-selected", String(b === btn));
      });
      fillScenarioTabs(btn.dataset.kind);
    });

    tabs?.addEventListener("click", (e) => {
      const btn = e.target.closest("button[data-id]");
      if (!btn) return;
      tabs.querySelectorAll("button").forEach((b) => {
        b.setAttribute("aria-selected", String(b === btn));
      });
      showAnimation(btn.dataset.id);
    });
  }

  document.getElementById("detail-tabs")?.addEventListener("click", (e) => {
    const btn = e.target.closest("button[data-tab]");
    if (!btn) return;
    setDetailTab(btn.dataset.tab);
  });

  await setDetailTab(state.detailTab || "source");
}

async function renderActiveComponent(id) {
  const detail = document.getElementById("component-detail");
  const component = id ? findComponent(id) : null;

  disposeAnimation();
  renderFamilyRail();

  if (!component || component.family !== state.family) {
    const tabs = state.family
      ? renderFamilyOverview(state.family, null) + renderSubcomponentTabs(state.family, null)
      : "";
    detail.innerHTML = `${tabs}<div class="detail-empty"><p>Select a block above.</p></div>`;
    state.activeComponent = null;
    return;
  }

  state.activeComponent = id;
  state.activeAnimId = component.animations?.[0]?.id ?? null;
  const family = familyMeta(component.family);
  const sourceLabel = family.sourceLabel || "Source";
  const subTabs =
    renderFamilyOverview(component.family, id) + renderSubcomponentTabs(component.family, id);

  if (component.status !== "active") {
    const statusLabel = component.status === "paused" ? "Paused" : "Planned";
    detail.innerHTML = `
      ${subTabs}
      <div class="detail-header">
        <p class="eyebrow">${statusLabel} · ${family.label}</p>
        <h2>${component.name}</h2>
        <p>${component.summary}</p>
      </div>
      <div class="detail-tabs" role="tablist" aria-label="Detail">
        <button type="button" role="tab" data-tab="source" aria-selected="true" disabled>${sourceLabel}</button>
        <button type="button" role="tab" data-tab="report" aria-selected="false" disabled>Verification</button>
        <button type="button" role="tab" data-tab="animation" aria-selected="false" disabled>Animation</button>
      </div>
      <div class="planned-panel">
        Same three panes as live cores - ${sourceLabel.toLowerCase()}, a verification
        report, and block / handshake animations - once this block ships.
      </div>`;
    return;
  }

  const anims = component.animations || [];
  const blockAnims = anims.filter((a) => (a.kind || "wave") === "block");
  const waveAnims = anims.filter((a) => (a.kind || "wave") === "wave");
  const initialKind = blockAnims.length ? "block" : "wave";
  const initialAnims = initialKind === "block" ? blockAnims : waveAnims;

  detail.innerHTML = `
    ${subTabs}
    <div class="detail-header">
      <p class="eyebrow">Verified · ${family.label}</p>
      <h2>${component.name}</h2>
      <p>${component.summary}</p>
    </div>

    <div class="detail-tabs" id="detail-tabs" role="tablist" aria-label="Detail">
      <button type="button" role="tab" data-tab="source" aria-selected="true">${sourceLabel}</button>
      <button type="button" role="tab" data-tab="report" aria-selected="false">Verification</button>
      <button type="button" role="tab" data-tab="animation" aria-selected="false">Animation</button>
    </div>

    <div class="detail-panel" data-panel="source">
      <p class="hint">${family.sourceHint || ""}</p>
      <div class="rtl-toolbar">
        <label>
          File
          <select id="source-select" aria-label="${sourceLabel} source file">
            ${component.sources
              .map((f) => `<option value="${f.path}">${f.label}</option>`)
              .join("")}
          </select>
        </label>
      </div>
      <pre class="rtl-view" tabindex="0"><code id="source-view" class="hljs">Loading…</code></pre>
    </div>

    <div class="detail-panel" data-panel="report" hidden>
      <p class="hint">Verification report from the repo - regression, coverage, SVA, and mutation results.</p>
      <article class="report-view" id="report-view"></article>
    </div>

    <div class="detail-panel" data-panel="animation" hidden>
      <p class="hint">Block dataflow diagrams and cycle-accurate handshake waves. Play, pause, or step through.</p>
      <div class="anim-kind-tabs" id="anim-kind-tabs" role="tablist" aria-label="Animation kind">
        ${
          blockAnims.length
            ? `<button type="button" role="tab" data-kind="block" aria-selected="${initialKind === "block"}">Block</button>`
            : ""
        }
        ${
          waveAnims.length
            ? `<button type="button" role="tab" data-kind="wave" aria-selected="${initialKind === "wave"}">Handshake</button>`
            : ""
        }
      </div>
      <div class="diagram-tabs" id="anim-tabs" role="tablist">
        ${initialAnims
          .map(
            (d, i) =>
              `<button type="button" role="tab" data-id="${d.id}" aria-selected="${i === 0}">${d.title}</button>`
          )
          .join("")}
      </div>
      <div class="anim-frame" id="anim-frame"><p class="hint" style="margin:0">Switch to this tab to play the animation.</p></div>
    </div>
  `;

  state.detailTab = "source";
  await wireActivePanels(component);
}

async function applyRoute() {
  const { view, family, componentId } = parseRoute();
  setView(view);

  if (view !== "catalog") {
    disposeAnimation();
    return;
  }

  if (!family) {
    location.replace("#catalog/pcie");
    return;
  }

  // Redirect legacy #catalog/io/... hashes
  const raw = (location.hash || "").replace(/^#/, "");
  if (raw.startsWith("catalog/io")) {
    const rest = raw.slice("catalog/io".length);
    location.replace(`#catalog/pcie${rest}`);
    return;
  }

  const familyChanged = state.family !== family;
  state.family = family;
  renderFamilyRail();

  if (componentId) {
    const comp = findComponent(componentId);
    if (!comp || comp.family !== family) {
      location.replace(`#catalog/${family}`);
      return;
    }
    if (familyChanged) state.detailTab = "source";
    await renderActiveComponent(componentId);
    return;
  }

  const first =
    componentsInFamily(family).find((c) => c.status === "active") ||
    componentsInFamily(family)[0];
  if (first) {
    location.replace(`#catalog/${family}/${first.id}`);
    return;
  }

  await renderActiveComponent(null);
}

function initContactForm() {
  const form = document.getElementById("contact-form");
  const note = document.getElementById("contact-form-note");
  if (!form) return;

  form.addEventListener("submit", (e) => {
    e.preventDefault();
    const data = new FormData(form);
    if (data.get("botcheck")) return;

    const name = String(data.get("name") ?? "").trim();
    const email = String(data.get("email") ?? "").trim();
    const topic = String(data.get("topic") ?? "").trim();
    const message = String(data.get("message") ?? "").trim();
    if (!name || !email || !message) {
      form.reportValidity();
      return;
    }

    const subject = `interface ip enquiry${topic && topic !== "Not sure yet" ? ` - ${topic}` : ""}`;
    const body = [`Name: ${name}`, `Email: ${email}`, `Topic: ${topic || "-"}`, "", message].join(
      "\n"
    );

    window.location.href = `mailto:patrickadrianpineda@gmail.com?subject=${encodeURIComponent(
      subject
    )}&body=${encodeURIComponent(body)}`;

    note.textContent = "Your email app should open now. Thanks for reaching out!";
    note.classList.add("is-ok");
  });
}

async function main() {
  initNav();
  initContactForm();

  try {
    state.catalog = await loadJson("data/catalog.json");
  } catch (err) {
    document.body.insertAdjacentHTML(
      "afterbegin",
      `<p class="err container">Could not load site data. ${err.message}</p>`
    );
    return;
  }

  window.addEventListener("hashchange", () => {
    applyRoute();
  });
  await applyRoute();
}

main();
