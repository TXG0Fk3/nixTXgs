const DEFAULT_REPO_URL = "https://github.com/TXG0Fk3/nixTXgs";
const DEFAULT_FLAKE_REF = "github:TXG0Fk3/nixTXgs";
const ALLOWED_PAGE_SIZES = [15, 30, 50];

const state = {
  catalog: null,
  type: "packages",
  query: "",
  sort: "relevance",
  page: 1,
  pageSize: 15,
  setupTab: "nixos",
  platforms: new Set(),
  licenses: new Set(),
  onlyWithBin: false,
  onlyFree: false,
  scopes: new Set(),
  optTypes: new Set(),
  onlyWithDefault: false,
  expandedKey: null,
  selectedIndex: -1,
  activeUsageTab: new Map(),
};

const dom = {
  metaRev: document.getElementById("meta-rev"),
  metaNixpkgs: document.getElementById("meta-nixpkgs"),
  metaPkgs: document.getElementById("meta-pkgs"),
  metaOpts: document.getElementById("meta-opts"),
  repoLink: document.getElementById("repo-link"),
  brandReset: document.getElementById("brand-reset"),
  tabPackages: document.getElementById("tab-packages"),
  tabOptions: document.getElementById("tab-options"),
  countPackages: document.getElementById("count-packages"),
  countOptions: document.getElementById("count-options"),
  searchInput: document.getElementById("search-input"),
  searchHotkey: document.getElementById("search-hotkey"),
  searchClearBtn: document.getElementById("search-clear-btn"),
  mobileFiltersBtn: document.getElementById("mobile-filters-btn"),
  filterSidebar: document.getElementById("filter-sidebar"),
  sortButtons: Array.from(document.querySelectorAll(".sort-btn")),
  facetContainer: document.getElementById("facet-container"),
  clearFiltersBtn: document.getElementById("clear-filters-btn"),
  resultsCountLabel: document.getElementById("results-count-label"),
  activeFilterPills: document.getElementById("active-filter-pills"),
  resultsList: document.getElementById("results-list"),
  paginationBar: document.getElementById("pagination-bar"),
  pageSizeButtons: Array.from(document.querySelectorAll(".page-size-btn")),
  pagePrevBtn: document.getElementById("page-prev-btn"),
  pageNextBtn: document.getElementById("page-next-btn"),
  pageStatus: document.getElementById("page-status"),
  footerIndexed: document.getElementById("footer-indexed"),
  footerCommitLink: document.getElementById("footer-commit-link"),
  setupOpenBtn: document.getElementById("setup-open-btn"),
  setupBackdrop: document.getElementById("setup-modal-backdrop"),
  setupTabs: Array.from(document.querySelectorAll(".setup-tab")),
  setupCopy: document.getElementById("setup-copy"),
  setupSnippet: document.getElementById("setup-snippet"),
  setupCopyBtn: document.getElementById("setup-copy-btn"),
  setupCloseBtn: document.getElementById("setup-close-btn"),
};

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined && text !== null) node.textContent = text;
  return node;
}

function getLicenseLabel(lic) {
  return lic.spdxId || lic.shortName || lic.fullName || "Unknown";
}

function getPackageLicenses(pkg) {
  if (!Array.isArray(pkg.licenses) || pkg.licenses.length === 0) {
    return ["UNSPECIFIED"];
  }
  return pkg.licenses.map(getLicenseLabel);
}

function getSetupGuide(tabId) {
  const flakeRef = state.catalog?.repo?.flakeRef || DEFAULT_FLAKE_REF;
  const guides = {
    nixos: {
      description:
        "Apply overlays.default and homeManagerModules.default once in your NixOS flake so every host and module can use nixTXgs packages and options globally.",
      snippet: `{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    nixTXgs = {
      url = "${flakeRef}";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, nixTXgs, ... }: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        { nixpkgs.overlays = [ nixTXgs.overlays.default ]; }
        ./configuration.nix
        home-manager.nixosModules.home-manager
        {
          home-manager.sharedModules = [ nixTXgs.homeManagerModules.default ];
          home-manager.users.alice = import ./home.nix;
        }
      ];
    };
  };
}`,
    },
    hm: {
      description:
        "Standalone Home Manager setup. Use homeManagerModules.default for all modules, or import individual modules like homeManagerModules.mocktail or homeManagerModules.squaredrop.",
      snippet: `{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    nixTXgs = {
      url = "${flakeRef}";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, nixTXgs, ... }: {
    homeConfigurations.alice = home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs {
        system = "x86_64-linux";
        overlays = [ nixTXgs.overlays.default ];
      };
      modules = [
        nixTXgs.homeManagerModules.default
        ./home.nix
      ];
    };
  };
}`,
    },
    steam: {
      description:
        "Use nixTXgs Proton builds declaratively in Steam (extraCompatPackages) and Bottles (via symlink to .steamcompattool in compatibilitytools.d).",
      snippet: `# In configuration.nix (NixOS):
programs.steam = {
  enable = true;
  extraCompatPackages = with pkgs; [
    proton-cachyos-v3
    proton-em
  ];
};

# In home.nix (Home Manager, also visible to Bottles):
home.file.".local/share/Steam/compatibilitytools.d/Proton-CachyOS-v3".source =
  pkgs.proton-cachyos-v3.steamcompattool;`,
    },
    cli: {
      description:
        "Try or build any package directly from the CLI without modifying your system configuration.",
      snippet: `# Run a binary directly
nix run ${flakeRef}#mocktail

# Open an ephemeral shell with packages
nix shell ${flakeRef}#rustconn ${flakeRef}#markpad

# Build a Steam compatibility tool output
nix build ${flakeRef}#proton-cachyos-v3.steamcompattool

# List all flake outputs
nix flake show ${flakeRef}`,
    },
  };
  return guides[tabId] || guides.nixos;
}

function renderHighlightedCode(container, text) {
  container.replaceChildren();
  const tokenPattern =
    /(#[^\n]*|"(?:\\.|[^"\\])*"|\b(?:let|in|with|inherit|import|if|then|else|inputs|outputs|system|pkgs|modules|overlays|sharedModules|users)\b|\b(?:true|false|null|[0-9]+)\b|\bnix(?=\s+(?:run|shell|build|flake))|\b(?:run|shell|build|flake|show)\b(?=\s)|\s--?[a-zA-Z0-9-]+)/g;

  let lastIndex = 0;
  let match;
  while ((match = tokenPattern.exec(text)) !== null) {
    if (match.index > lastIndex) {
      container.appendChild(document.createTextNode(text.slice(lastIndex, match.index)));
    }
    const raw = match[0];
    if (raw.startsWith("#")) {
      container.appendChild(el("span", "tok-comment", raw));
    } else if (raw.startsWith('"')) {
      container.appendChild(el("span", "tok-string", raw));
    } else if (/^\s--?/.test(raw)) {
      const lead = raw.match(/^\s*/)[0];
      if (lead) container.appendChild(document.createTextNode(lead));
      container.appendChild(el("span", "tok-flag", raw.slice(lead.length)));
    } else if (/^(?:true|false|null|[0-9]+)$/.test(raw)) {
      container.appendChild(el("span", "tok-literal", raw));
    } else if (/^(?:nix|run|shell|build|flake|show)$/.test(raw)) {
      container.appendChild(el("span", "tok-cmd", raw));
    } else {
      container.appendChild(el("span", "tok-keyword", raw));
    }
    lastIndex = tokenPattern.lastIndex;
  }
  if (lastIndex < text.length) {
    container.appendChild(document.createTextNode(text.slice(lastIndex)));
  }
}

function getOptionCountForPackage(pkgAttr) {
  const opts = state.catalog?.options || [];
  let count = 0;
  for (const opt of opts) {
    if (opt.moduleName === pkgAttr) count += 1;
  }
  return count;
}

function openOptionsForModule(moduleName) {
  state.type = "options";
  state.query = moduleName;
  state.page = 1;
  state.expandedKey = null;
  state.selectedIndex = -1;
  state.scopes.clear();
  state.optTypes.clear();
  state.onlyWithDefault = false;
  render();
}

function renderSetupModal() {
  const guide = getSetupGuide(state.setupTab);
  dom.setupCopy.textContent = guide.description;
  renderHighlightedCode(dom.setupSnippet, guide.snippet);
  for (const btn of dom.setupTabs) {
    btn.setAttribute("aria-selected", String(btn.dataset.setupTab === state.setupTab));
  }
}

async function copyText(text, button) {
  try {
    await navigator.clipboard.writeText(text);
    const original = button.dataset.label || button.textContent;
    button.dataset.label = original;
    button.textContent = "COPIED";
    button.classList.add("is-copied");
    window.setTimeout(() => {
      button.textContent = original;
      button.classList.remove("is-copied");
    }, 1400);
  } catch {
    button.textContent = "COPY FAILED";
  }
}

function readStateFromUrl() {
  const params = new URLSearchParams(window.location.search);
  const type = params.get("type");
  state.type = type === "options" ? "options" : "packages";
  state.query = params.get("query") || "";

  const sort = params.get("sort");
  state.sort = sort === "asc" || sort === "desc" ? sort : "relevance";

  state.platforms = new Set(params.getAll("platform").filter(Boolean));
  state.licenses = new Set(params.getAll("license").filter(Boolean));
  state.onlyWithBin = params.get("bin") === "1";
  state.onlyFree = params.get("free") === "1";

  state.scopes = new Set(params.getAll("scope").filter(Boolean));
  state.optTypes = new Set(params.getAll("optType").filter(Boolean));
  state.onlyWithDefault = params.get("hasDefault") === "1";

  state.expandedKey = params.get("show") || null;

  const parsedSize = Number.parseInt(params.get("size") || "15", 10);
  state.pageSize = ALLOWED_PAGE_SIZES.includes(parsedSize) ? parsedSize : 15;

  const parsedPage = Number.parseInt(params.get("page") || "1", 10);
  state.page = Number.isFinite(parsedPage) && parsedPage > 0 ? parsedPage : 1;
}

function syncUrl() {
  const params = new URLSearchParams();
  if (state.type !== "packages") params.set("type", state.type);
  if (state.query.trim()) params.set("query", state.query.trim());
  if (state.sort !== "relevance") params.set("sort", state.sort);
  if (state.page > 1) params.set("page", String(state.page));
  if (state.pageSize !== 15) params.set("size", String(state.pageSize));

  if (state.type === "packages") {
    for (const p of Array.from(state.platforms).sort()) params.append("platform", p);
    for (const l of Array.from(state.licenses).sort()) params.append("license", l);
    if (state.onlyWithBin) params.set("bin", "1");
    if (state.onlyFree) params.set("free", "1");
  } else {
    for (const s of Array.from(state.scopes).sort()) params.append("scope", s);
    for (const t of Array.from(state.optTypes).sort()) params.append("optType", t);
    if (state.onlyWithDefault) params.set("hasDefault", "1");
  }

  if (state.expandedKey) params.set("show", state.expandedKey);

  const qs = params.toString();
  const nextUrl = qs ? `${window.location.pathname}?${qs}` : window.location.pathname;
  window.history.replaceState(null, "", nextUrl);
}

function scorePackage(pkg, tokens) {
  if (tokens.length === 0) return 1;
  const attr = pkg.attr.toLowerCase();
  const pname = (pkg.pname || "").toLowerCase();
  const mainProg = (pkg.mainProgram || "").toLowerCase();
  const desc = (pkg.description || "").toLowerCase();
  const lics = getPackageLicenses(pkg).join(" ").toLowerCase();
  const plats = (pkg.systems || []).join(" ").toLowerCase();

  let total = 0;
  for (const tok of tokens) {
    let score = 0;
    if (attr === tok || pname === tok) score = 120;
    else if (attr.startsWith(tok) || pname.startsWith(tok)) score = 80;
    else if (attr.includes(tok) || pname.includes(tok)) score = 55;
    else if (mainProg === tok) score = 50;
    else if (mainProg.includes(tok)) score = 35;
    else if (desc.includes(tok)) score = 20;
    else if (lics.includes(tok) || plats.includes(tok)) score = 10;

    if (score === 0) return 0;
    total += score;
  }
  return total;
}

function scoreOption(opt, tokens) {
  if (tokens.length === 0) return 1;
  const name = opt.name.toLowerCase();
  const desc = (opt.description || "").toLowerCase();
  const optType = (opt.type || "").toLowerCase();
  const scope = (opt.moduleType || "").toLowerCase();

  let total = 0;
  for (const tok of tokens) {
    let score = 0;
    if (name === tok) score = 120;
    else if (name.startsWith(tok)) score = 80;
    else if (name.includes(tok)) score = 55;
    else if (desc.includes(tok)) score = 20;
    else if (optType.includes(tok) || scope.includes(tok)) score = 10;

    if (score === 0) return 0;
    total += score;
  }
  return total;
}

function getFilteredPackages() {
  const all = state.catalog?.packages || [];
  const tokens = state.query.trim().toLowerCase().split(/\s+/).filter(Boolean);

  const scored = [];
  for (const pkg of all) {
    if (state.platforms.size > 0) {
      const hasAny = (pkg.systems || []).some((s) => state.platforms.has(s));
      if (!hasAny) continue;
    }
    if (state.licenses.size > 0) {
      const pkgLics = getPackageLicenses(pkg);
      const hasAny = pkgLics.some((l) => state.licenses.has(l));
      if (!hasAny) continue;
    }
    if (state.onlyWithBin && !pkg.mainProgram) continue;
    if (state.onlyFree && pkg.unfree) continue;

    const score = scorePackage(pkg, tokens);
    if (score > 0) scored.push({ item: pkg, score });
  }

  scored.sort((a, b) => {
    if (state.sort === "asc") return a.item.attr.localeCompare(b.item.attr);
    if (state.sort === "desc") return b.item.attr.localeCompare(a.item.attr);
    if (b.score !== a.score) return b.score - a.score;
    return a.item.attr.localeCompare(b.item.attr);
  });

  return scored.map((entry) => entry.item);
}

function getFilteredOptions() {
  const all = state.catalog?.options || [];
  const tokens = state.query.trim().toLowerCase().split(/\s+/).filter(Boolean);

  const scored = [];
  for (const opt of all) {
    if (state.scopes.size > 0 && !state.scopes.has(opt.moduleType)) continue;
    if (state.optTypes.size > 0 && !state.optTypes.has(opt.type || "unknown")) continue;
    if (state.onlyWithDefault && (opt.default === null || opt.default === undefined)) continue;

    const score = scoreOption(opt, tokens);
    if (score > 0) scored.push({ item: opt, score });
  }

  scored.sort((a, b) => {
    if (state.sort === "asc") return a.item.name.localeCompare(b.item.name);
    if (state.sort === "desc") return b.item.name.localeCompare(a.item.name);
    if (b.score !== a.score) return b.score - a.score;
    return a.item.name.localeCompare(b.item.name);
  });

  return scored.map((entry) => entry.item);
}

function hasActiveFilters() {
  if (state.type === "packages") {
    return (
      state.platforms.size > 0 ||
      state.licenses.size > 0 ||
      state.onlyWithBin ||
      state.onlyFree
    );
  }
  return state.scopes.size > 0 || state.optTypes.size > 0 || state.onlyWithDefault;
}

function clearFilters() {
  if (state.type === "packages") {
    state.platforms.clear();
    state.licenses.clear();
    state.onlyWithBin = false;
    state.onlyFree = false;
  } else {
    state.scopes.clear();
    state.optTypes.clear();
    state.onlyWithDefault = false;
  }
  state.page = 1;
  state.selectedIndex = -1;
  render();
}

function buildFacetSection(title, items) {
  const section = el("div", "sidebar-section");
  section.appendChild(el("div", "sidebar-heading", title));

  const list = el("div", "facet-list");
  if (items.length === 0) {
    list.appendChild(el("span", "facet-count", "NONE AVAILABLE"));
  } else {
    for (const item of items) {
      const label = el("label", "facet-item");
      const left = el("span", "facet-left");
      const checkbox = el("input", "ms-checkbox");
      checkbox.type = "checkbox";
      checkbox.checked = item.checked;
      checkbox.addEventListener("change", () => {
        item.onToggle(checkbox.checked);
        state.page = 1;
        state.selectedIndex = -1;
        render();
      });

      left.appendChild(checkbox);
      left.appendChild(el("span", "facet-label", item.label));

      label.appendChild(left);
      label.appendChild(el("span", "facet-count", String(item.count)));
      list.appendChild(label);
    }
  }

  section.appendChild(list);
  return section;
}

function renderSidebar() {
  dom.facetContainer.replaceChildren();

  if (state.type === "packages") {
    const pkgs = state.catalog?.packages || [];
    const platformCounts = new Map();
    const licenseCounts = new Map();
    let binCount = 0;
    let freeCount = 0;

    for (const pkg of pkgs) {
      for (const sys of pkg.systems || []) {
        platformCounts.set(sys, (platformCounts.get(sys) || 0) + 1);
      }
      for (const lic of getPackageLicenses(pkg)) {
        licenseCounts.set(lic, (licenseCounts.get(lic) || 0) + 1);
      }
      if (pkg.mainProgram) binCount += 1;
      if (!pkg.unfree) freeCount += 1;
    }

    const platformItems = Array.from(platformCounts.entries())
      .sort((a, b) => a[0].localeCompare(b[0]))
      .map(([name, count]) => ({
        label: name,
        count,
        checked: state.platforms.has(name),
        onToggle: (checked) => (checked ? state.platforms.add(name) : state.platforms.delete(name)),
      }));

    const licenseItems = Array.from(licenseCounts.entries())
      .sort((a, b) => a[0].localeCompare(b[0]))
      .map(([name, count]) => ({
        label: name,
        count,
        checked: state.licenses.has(name),
        onToggle: (checked) => (checked ? state.licenses.add(name) : state.licenses.delete(name)),
      }));

    const attrItems = [
      {
        label: "has mainProgram",
        count: binCount,
        checked: state.onlyWithBin,
        onToggle: (checked) => {
          state.onlyWithBin = checked;
        },
      },
      {
        label: "free license",
        count: freeCount,
        checked: state.onlyFree,
        onToggle: (checked) => {
          state.onlyFree = checked;
        },
      },
    ];

    dom.facetContainer.appendChild(buildFacetSection("PLATFORM", platformItems));
    dom.facetContainer.appendChild(buildFacetSection("LICENSE", licenseItems));
    dom.facetContainer.appendChild(buildFacetSection("ATTRIBUTES", attrItems));
  } else {
    const opts = state.catalog?.options || [];
    const scopeCounts = new Map();
    const typeCounts = new Map();
    let defaultCount = 0;

    for (const opt of opts) {
      scopeCounts.set(opt.moduleType, (scopeCounts.get(opt.moduleType) || 0) + 1);
      const t = opt.type || "unknown";
      typeCounts.set(t, (typeCounts.get(t) || 0) + 1);
      if (opt.default !== null && opt.default !== undefined) defaultCount += 1;
    }

    const scopeItems = Array.from(scopeCounts.entries())
      .sort((a, b) => a[0].localeCompare(b[0]))
      .map(([name, count]) => ({
        label: name,
        count,
        checked: state.scopes.has(name),
        onToggle: (checked) => (checked ? state.scopes.add(name) : state.scopes.delete(name)),
      }));

    const typeItems = Array.from(typeCounts.entries())
      .sort((a, b) => a[0].localeCompare(b[0]))
      .map(([name, count]) => ({
        label: name,
        count,
        checked: state.optTypes.has(name),
        onToggle: (checked) => (checked ? state.optTypes.add(name) : state.optTypes.delete(name)),
      }));

    const attrItems = [
      {
        label: "has default",
        count: defaultCount,
        checked: state.onlyWithDefault,
        onToggle: (checked) => {
          state.onlyWithDefault = checked;
        },
      },
    ];

    dom.facetContainer.appendChild(buildFacetSection("SCOPE", scopeItems));
    dom.facetContainer.appendChild(buildFacetSection("TYPE", typeItems));
    dom.facetContainer.appendChild(buildFacetSection("ATTRIBUTES", attrItems));
  }

  dom.clearFiltersBtn.disabled = !hasActiveFilters();
}

function renderActivePills() {
  dom.activeFilterPills.replaceChildren();
  const pills = [];

  if (state.type === "packages") {
    for (const p of state.platforms) {
      pills.push({ label: `PLATFORM:${p} [x]`, remove: () => state.platforms.delete(p) });
    }
    for (const l of state.licenses) {
      pills.push({ label: `LICENSE:${l} [x]`, remove: () => state.licenses.delete(l) });
    }
    if (state.onlyWithBin) {
      pills.push({
        label: "BIN:ONLY [x]",
        remove: () => {
          state.onlyWithBin = false;
        },
      });
    }
    if (state.onlyFree) {
      pills.push({
        label: "FREE:ONLY [x]",
        remove: () => {
          state.onlyFree = false;
        },
      });
    }
  } else {
    for (const s of state.scopes) {
      pills.push({ label: `SCOPE:${s} [x]`, remove: () => state.scopes.delete(s) });
    }
    for (const t of state.optTypes) {
      pills.push({ label: `TYPE:${t} [x]`, remove: () => state.optTypes.delete(t) });
    }
    if (state.onlyWithDefault) {
      pills.push({
        label: "DEFAULT:SET [x]",
        remove: () => {
          state.onlyWithDefault = false;
        },
      });
    }
  }

  for (const pill of pills) {
    const btn = el("button", "active-pill", pill.label);
    btn.type = "button";
    btn.addEventListener("click", () => {
      pill.remove();
      render();
    });
    dom.activeFilterPills.appendChild(btn);
  }
}

function buildUsageCommands(pkg) {
  const flakeRef = state.catalog?.repo?.flakeRef || DEFAULT_FLAKE_REF;
  const commands = [];
  if (pkg.mainProgram) {
    commands.push({
      id: "run",
      label: "NIX RUN",
      code: `nix run ${flakeRef}#${pkg.attr}`,
    });
  }
  commands.push({
    id: "shell",
    label: "NIX SHELL",
    code: `nix shell ${flakeRef}#${pkg.attr}`,
  });
  commands.push({
    id: "flake",
    label: "FLAKE",
    code: `# In your flake.nix outputs / configuration.nix:\nenvironment.systemPackages = [\n  inputs.nixtxgs.packages.\${pkgs.stdenv.hostPlatform.system}.${pkg.attr}\n];`,
  });
  commands.push({
    id: "overlay",
    label: "OVERLAY",
    code: `# With nixtxgs.overlays.default applied:\nenvironment.systemPackages = with pkgs; [\n  ${pkg.attr}\n];`,
  });
  return commands;
}

function buildUsageBox(itemKey, commands) {
  const box = el("div", "usage-box");
  const header = el("div", "usage-header");
  const tabs = el("div", "usage-tabs");
  const codeBlock = el("pre", "code-block");
  const copyBtn = el("button", "ms-btn copy-btn", "COPY");
  copyBtn.type = "button";

  const selectedId = state.activeUsageTab.get(itemKey);
  let activeCmd = commands.find((c) => c.id === selectedId) || commands[0];

  function updateCode() {
    renderHighlightedCode(codeBlock, activeCmd.code);
    for (const btn of tabs.children) {
      btn.setAttribute("aria-selected", String(btn.dataset.cmdId === activeCmd.id));
    }
  }

  for (const cmd of commands) {
    const tabBtn = el("button", "usage-tab", cmd.label);
    tabBtn.type = "button";
    tabBtn.dataset.cmdId = cmd.id;
    tabBtn.setAttribute("aria-selected", String(cmd.id === activeCmd.id));
    tabBtn.addEventListener("click", () => {
      activeCmd = cmd;
      state.activeUsageTab.set(itemKey, cmd.id);
      updateCode();
    });
    tabs.appendChild(tabBtn);
  }

  copyBtn.addEventListener("click", () => copyText(activeCmd.code, copyBtn));

  header.appendChild(tabs);
  header.appendChild(copyBtn);
  box.appendChild(header);
  box.appendChild(codeBlock);
  updateCode();
  return box;
}

function createMetaRow(label, valueNodeOrText) {
  const tr = document.createElement("tr");
  tr.appendChild(el("th", null, label));
  const td = document.createElement("td");
  if (typeof valueNodeOrText === "string") {
    td.textContent = valueNodeOrText;
  } else {
    td.appendChild(valueNodeOrText);
  }
  tr.appendChild(td);
  return tr;
}

function renderPackageDetail(pkg) {
  const detail = el("div", "result-detail");

  if (pkg.longDescription) {
    detail.appendChild(el("p", "detail-long-desc", pkg.longDescription));
  }

  const table = el("table", "meta-table");
  const tbody = document.createElement("tbody");

  tbody.appendChild(createMetaRow("ATTRIBUTE", pkg.attr));
  tbody.appendChild(createMetaRow("VERSION", pkg.version || "unversioned"));

  const licWrap = el("div", "result-badges");
  if (Array.isArray(pkg.licenses) && pkg.licenses.length > 0) {
    for (const lic of pkg.licenses) {
      const badgeClass = lic.free === false ? "ms-badge ms-badge-warn" : "ms-badge ms-badge-ok";
      const label = `${getLicenseLabel(lic)} (${lic.fullName})`;
      if (lic.url) {
        const link = el("a", badgeClass, label);
        link.href = lic.url;
        link.target = "_blank";
        link.rel = "noopener noreferrer";
        licWrap.appendChild(link);
      } else {
        licWrap.appendChild(el("span", badgeClass, label));
      }
    }
  } else {
    licWrap.appendChild(el("span", "ms-badge ms-badge-muted", "UNSPECIFIED"));
  }
  tbody.appendChild(createMetaRow("LICENSE", licWrap));

  const platWrap = el("div", "result-badges");
  for (const sys of pkg.systems || []) {
    platWrap.appendChild(el("span", "ms-badge ms-badge-blue", sys));
  }
  tbody.appendChild(createMetaRow("PLATFORMS", platWrap));

  tbody.appendChild(createMetaRow("MAIN PROGRAM", pkg.mainProgram || "none"));

  if (pkg.homepage) {
    const hpLink = el("a", null, pkg.homepage);
    hpLink.href = pkg.homepage;
    hpLink.target = "_blank";
    hpLink.rel = "noopener noreferrer";
    tbody.appendChild(createMetaRow("HOMEPAGE", hpLink));
  }

  if (pkg.sourceUrl) {
    const srcLink = el("a", null, pkg.sourcePath || "package.nix");
    srcLink.href = pkg.sourceUrl;
    srcLink.target = "_blank";
    srcLink.rel = "noopener noreferrer";
    tbody.appendChild(createMetaRow("SOURCE", srcLink));
  }

  table.appendChild(tbody);
  detail.appendChild(table);
  detail.appendChild(buildUsageBox(`pkg:${pkg.attr}`, buildUsageCommands(pkg)));

  return detail;
}

function renderOptionDetail(opt) {
  const detail = el("div", "result-detail");
  const table = el("table", "meta-table");
  const tbody = document.createElement("tbody");

  tbody.appendChild(createMetaRow("OPTION", opt.name));
  tbody.appendChild(createMetaRow("SCOPE", `${opt.moduleType} (${opt.moduleName})`));
  tbody.appendChild(createMetaRow("TYPE", opt.type || "unknown"));
  if (opt.default !== null && opt.default !== undefined) {
    tbody.appendChild(createMetaRow("DEFAULT", String(opt.default)));
  }
  if (opt.example !== null && opt.example !== undefined) {
    tbody.appendChild(createMetaRow("EXAMPLE", String(opt.example)));
  }

  if (Array.isArray(opt.declarations) && opt.declarations.length > 0) {
    const links = el("div", "meta-links");
    for (const decl of opt.declarations) {
      const a = el("a", null, decl.path);
      a.href = decl.url;
      a.target = "_blank";
      a.rel = "noopener noreferrer";
      links.appendChild(a);
    }
    tbody.appendChild(createMetaRow("DECLARED IN", links));
  }

  table.appendChild(tbody);
  detail.appendChild(table);

  const snippet = `${opt.name} = ${opt.example ?? opt.default ?? "..."};`;
  detail.appendChild(
    buildUsageBox(`opt:${opt.moduleType}:${opt.name}`, [
      { id: "nix", label: "NIX CONFIG", code: snippet },
    ])
  );

  return detail;
}

function renderEmptyState() {
  const wrap = el("div", "empty-state");
  const box = el("div", "empty-box");

  if (state.type === "options" && (state.catalog?.options || []).length === 0) {
    box.appendChild(el("div", "empty-title", "0 OPTIONS REGISTERED"));
    box.appendChild(
      el(
        "p",
        "empty-copy",
        "This repository currently exports standalone packages only. Once nixosModules or homeManagerModules are added to flake.nix, their options will be indexed here automatically."
      )
    );
    const switchBtn = el("button", "ms-btn", "BROWSE PACKAGES");
    switchBtn.type = "button";
    switchBtn.addEventListener("click", () => {
      state.type = "packages";
      state.expandedKey = null;
      state.selectedIndex = -1;
      render();
    });
    box.appendChild(switchBtn);
  } else {
    box.appendChild(el("div", "empty-title", `NO MATCHING ${state.type.toUpperCase()}`));
    box.appendChild(
      el("p", "empty-copy", "Adjust your search query or clear active sidebar filters.")
    );
    const resetBtn = el("button", "ms-btn", "RESET SEARCH & FILTERS");
    resetBtn.type = "button";
    resetBtn.addEventListener("click", () => {
      state.query = "";
      clearFilters();
    });
    box.appendChild(resetBtn);
  }

  wrap.appendChild(box);
  dom.resultsList.appendChild(wrap);
}

function renderPagination(totalFiltered) {
  const totalPages = Math.max(1, Math.ceil(totalFiltered / state.pageSize));
  if (state.page > totalPages) state.page = totalPages;
  if (state.page < 1) state.page = 1;

  if (totalFiltered === 0) {
    dom.paginationBar.hidden = true;
    return totalPages;
  }

  dom.paginationBar.hidden = false;
  dom.pageStatus.textContent = `PAGE ${state.page} / ${totalPages}`;
  dom.pagePrevBtn.disabled = state.page <= 1;
  dom.pageNextBtn.disabled = state.page >= totalPages;

  for (const btn of dom.pageSizeButtons) {
    btn.setAttribute("aria-pressed", String(Number(btn.dataset.size) === state.pageSize));
  }

  return totalPages;
}

function getItemKey(item) {
  return state.type === "packages" ? item.attr : `${item.moduleType}:${item.name}`;
}

function renderResults() {
  dom.resultsList.replaceChildren();

  const items = state.type === "packages" ? getFilteredPackages() : getFilteredOptions();
  const total =
    state.type === "packages"
      ? (state.catalog?.packages || []).length
      : (state.catalog?.options || []).length;

  renderActivePills();

  if (items.length === 0) {
    dom.resultsCountLabel.textContent = `SHOWING 0 OF ${total} ${state.type.toUpperCase()}`;
    renderPagination(0);
    renderEmptyState();
    return;
  }

  if (state.expandedKey) {
    const matchIdx = items.findIndex((item) => getItemKey(item) === state.expandedKey);
    if (matchIdx >= 0) {
      const targetPage = Math.floor(matchIdx / state.pageSize) + 1;
      if (state.page !== targetPage) {
        state.page = targetPage;
      }
    }
  }

  renderPagination(items.length);

  const start = (state.page - 1) * state.pageSize;
  const end = Math.min(start + state.pageSize, items.length);
  const pageItems = items.slice(start, end);

  dom.resultsCountLabel.textContent = `SHOWING ${start + 1}-${end} OF ${items.length} ${state.type.toUpperCase()}`;

  if (state.selectedIndex >= pageItems.length) {
    state.selectedIndex = pageItems.length - 1;
  }

  pageItems.forEach((item, idx) => {
    const key = getItemKey(item);
    const isExpanded = state.expandedKey === key;
    const isSelected = state.selectedIndex === idx;

    const card = el("article", "result-card");
    if (isExpanded) card.classList.add("is-expanded");
    if (isSelected) card.classList.add("is-selected");
    card.dataset.key = key;

    const summaryBtn = el("button", "result-summary-btn");
    summaryBtn.type = "button";
    summaryBtn.setAttribute("aria-expanded", String(isExpanded));

    const topRow = el("div", "result-top");
    const titleGroup = el("div", "result-title-group");

    if (state.type === "packages") {
      titleGroup.appendChild(el("span", "result-name", item.attr));
      if (item.version) {
        titleGroup.appendChild(el("span", "ms-badge ms-badge-invert", `v${item.version}`));
      }
      if (item.broken) {
        titleGroup.appendChild(el("span", "ms-badge ms-badge-err", "BROKEN"));
      }
      if (item.unfree) {
        titleGroup.appendChild(el("span", "ms-badge ms-badge-warn", "UNFREE"));
      }
    } else {
      titleGroup.appendChild(el("span", "result-name", item.name));
      titleGroup.appendChild(el("span", "ms-badge ms-badge-accent", item.moduleType));
    }

    const badges = el("div", "result-badges");
    if (state.type === "packages") {
      const optCount = getOptionCountForPackage(item.attr);
      if (optCount > 0) {
        const optBadge = el("span", "ms-badge ms-badge-link", `OPTIONS:${optCount}`);
        optBadge.setAttribute("role", "button");
        optBadge.tabIndex = 0;
        optBadge.title = `View ${optCount} options for ${item.attr}`;
        const goToOptions = (e) => {
          e.stopPropagation();
          e.preventDefault();
          openOptionsForModule(item.attr);
        };
        optBadge.addEventListener("click", goToOptions);
        optBadge.addEventListener("keydown", (e) => {
          if (e.key === "Enter" || e.key === " ") goToOptions(e);
        });
        badges.appendChild(optBadge);
      }
      if (item.mainProgram) {
        badges.appendChild(el("span", "ms-badge ms-badge-muted", `BIN:${item.mainProgram}`));
      }
      for (const lic of getPackageLicenses(item)) {
        const cls =
          lic === "UNSPECIFIED"
            ? "ms-badge ms-badge-muted"
            : item.unfree
              ? "ms-badge ms-badge-warn"
              : "ms-badge ms-badge-ok";
        badges.appendChild(el("span", cls, lic));
      }
      for (const sys of item.systems || []) {
        badges.appendChild(el("span", "ms-badge ms-badge-blue", sys));
      }
    } else if (item.type) {
      badges.appendChild(el("span", "ms-badge ms-badge-muted", item.type));
    }

    badges.appendChild(el("span", "expand-indicator", isExpanded ? "[-]" : "[+]"));

    topRow.appendChild(titleGroup);
    topRow.appendChild(badges);

    const desc = el("p", "result-desc", item.description || "No description provided.");
    summaryBtn.appendChild(topRow);
    summaryBtn.appendChild(desc);

    summaryBtn.addEventListener("click", () => {
      state.selectedIndex = idx;
      state.expandedKey = isExpanded ? null : key;
      render();
    });

    card.appendChild(summaryBtn);
    if (isExpanded) {
      card.appendChild(
        state.type === "packages" ? renderPackageDetail(item) : renderOptionDetail(item)
      );
    }

    dom.resultsList.appendChild(card);
  });
}

function renderMetadata() {
  const cat = state.catalog;
  if (!cat) return;

  const pkgCount = (cat.packages || []).length;
  const optCount = (cat.options || []).length;
  const shortCommit = cat.repo?.shortCommit || "master";
  const repoUrl = cat.repo?.url || DEFAULT_REPO_URL;

  dom.metaRev.textContent = shortCommit;
  dom.metaNixpkgs.textContent = cat.nixpkgs?.shortRev || "unknown";
  dom.metaPkgs.textContent = String(pkgCount);
  dom.metaOpts.textContent = String(optCount);

  dom.countPackages.textContent = String(pkgCount);
  dom.countOptions.textContent = String(optCount);

  dom.repoLink.href = repoUrl;
  dom.footerIndexed.textContent = (cat.generatedAt || "").slice(0, 10) || "unknown";
  dom.footerCommitLink.textContent = shortCommit;
  dom.footerCommitLink.href = `${repoUrl}/commit/${cat.repo?.commit || "master"}`;

  renderSetupModal();
}

function render() {
  dom.tabPackages.setAttribute("aria-selected", String(state.type === "packages"));
  dom.tabOptions.setAttribute("aria-selected", String(state.type === "options"));

  if (dom.searchInput.value !== state.query) {
    dom.searchInput.value = state.query;
  }
  const hasQuery = state.query.trim().length > 0;
  dom.searchClearBtn.hidden = !hasQuery;
  dom.searchHotkey.hidden = hasQuery;

  for (const btn of dom.sortButtons) {
    btn.setAttribute("aria-pressed", String(btn.dataset.sort === state.sort));
  }

  renderSidebar();
  renderResults();
  syncUrl();
}

function openSetupModal() {
  renderSetupModal();
  dom.setupBackdrop.hidden = false;
  dom.setupCopyBtn.focus();
}

function closeSetupModal() {
  dom.setupBackdrop.hidden = true;
  dom.setupOpenBtn.focus();
}

function bindEvents() {
  dom.brandReset.addEventListener("click", (e) => {
    e.preventDefault();
    state.type = "packages";
    state.query = "";
    state.sort = "relevance";
    state.page = 1;
    state.expandedKey = null;
    state.selectedIndex = -1;
    clearFilters();
  });

  [dom.tabPackages, dom.tabOptions].forEach((tab) => {
    tab.addEventListener("click", () => {
      const nextType = tab.dataset.type;
      if (nextType && nextType !== state.type) {
        state.type = nextType;
        state.page = 1;
        state.expandedKey = null;
        state.selectedIndex = -1;
        render();
      }
    });
  });

  dom.searchInput.addEventListener("input", () => {
    state.query = dom.searchInput.value;
    state.page = 1;
    state.selectedIndex = -1;
    render();
  });

  dom.searchClearBtn.addEventListener("click", () => {
    state.query = "";
    state.page = 1;
    state.selectedIndex = -1;
    render();
    dom.searchInput.focus();
  });

  dom.mobileFiltersBtn.addEventListener("click", () => {
    const isOpen = dom.filterSidebar.classList.toggle("is-open");
    dom.mobileFiltersBtn.setAttribute("aria-expanded", String(isOpen));
  });

  for (const btn of dom.sortButtons) {
    btn.addEventListener("click", () => {
      state.sort = btn.dataset.sort || "relevance";
      state.page = 1;
      state.selectedIndex = -1;
      render();
    });
  }

  for (const btn of dom.pageSizeButtons) {
    btn.addEventListener("click", () => {
      const nextSize = Number(btn.dataset.size);
      if (ALLOWED_PAGE_SIZES.includes(nextSize) && nextSize !== state.pageSize) {
        state.pageSize = nextSize;
        state.page = 1;
        state.selectedIndex = -1;
        render();
        dom.resultsList.scrollTop = 0;
      }
    });
  }

  dom.pagePrevBtn.addEventListener("click", () => {
    if (state.page > 1) {
      state.page -= 1;
      state.selectedIndex = -1;
      render();
      dom.resultsList.scrollTop = 0;
    }
  });

  dom.pageNextBtn.addEventListener("click", () => {
    state.page += 1;
    state.selectedIndex = -1;
    render();
    dom.resultsList.scrollTop = 0;
  });

  dom.clearFiltersBtn.addEventListener("click", clearFilters);

  for (const btn of dom.setupTabs) {
    btn.addEventListener("click", () => {
      state.setupTab = btn.dataset.setupTab || "nixos";
      renderSetupModal();
    });
  }

  dom.setupOpenBtn.addEventListener("click", openSetupModal);
  dom.setupCloseBtn.addEventListener("click", closeSetupModal);
  dom.setupCopyBtn.addEventListener("click", () =>
    copyText(getSetupGuide(state.setupTab).snippet, dom.setupCopyBtn)
  );
  dom.setupBackdrop.addEventListener("click", (e) => {
    if (e.target === dom.setupBackdrop) closeSetupModal();
  });

  window.addEventListener("popstate", () => {
    readStateFromUrl();
    render();
  });

  document.addEventListener("keydown", (e) => {
    const modalOpen = !dom.setupBackdrop.hidden;
    if (modalOpen) {
      if (e.key === "Escape") {
        e.preventDefault();
        closeSetupModal();
      } else if (e.key === "c" && !e.metaKey && !e.ctrlKey) {
        e.preventDefault();
        copyText(getSetupGuide(state.setupTab).snippet, dom.setupCopyBtn);
      }
      return;
    }

    const active = document.activeElement;
    const isTyping = active === dom.searchInput;

    if (e.key === "/" && !isTyping) {
      e.preventDefault();
      dom.searchInput.focus();
      dom.searchInput.select();
      return;
    }

    if (e.key === "?" && !isTyping) {
      e.preventDefault();
      openSetupModal();
      return;
    }

    if (e.key === "Escape") {
      if (isTyping && state.query) {
        state.query = "";
        render();
      } else if (isTyping) {
        dom.searchInput.blur();
      } else if (state.expandedKey) {
        state.expandedKey = null;
        render();
      }
      return;
    }

    if (isTyping) return;

    if (e.key === "[" && !dom.pagePrevBtn.disabled) {
      e.preventDefault();
      dom.pagePrevBtn.click();
      return;
    }

    if (e.key === "]" && !dom.pageNextBtn.disabled) {
      e.preventDefault();
      dom.pageNextBtn.click();
      return;
    }

    const cards = Array.from(dom.resultsList.querySelectorAll(".result-card"));
    if (cards.length === 0) return;

    if (e.key === "j" || e.key === "ArrowDown") {
      e.preventDefault();
      state.selectedIndex = Math.min(cards.length - 1, state.selectedIndex + 1);
      renderResults();
      const target = dom.resultsList.querySelectorAll(".result-card")[state.selectedIndex];
      if (target) target.scrollIntoView({ block: "nearest" });
    } else if (e.key === "k" || e.key === "ArrowUp") {
      e.preventDefault();
      state.selectedIndex = Math.max(0, state.selectedIndex <= 0 ? 0 : state.selectedIndex - 1);
      renderResults();
      const target = dom.resultsList.querySelectorAll(".result-card")[state.selectedIndex];
      if (target) target.scrollIntoView({ block: "nearest" });
    } else if (e.key === "Enter" && state.selectedIndex >= 0 && state.selectedIndex < cards.length) {
      e.preventDefault();
      const selectedKey = cards[state.selectedIndex].dataset.key;
      state.expandedKey = state.expandedKey === selectedKey ? null : selectedKey;
      render();
    }
  });
}

function renderFatalError(message) {
  dom.resultsCountLabel.textContent = "CATALOG ERROR";
  const wrap = el("div", "empty-state");
  const box = el("div", "empty-box is-error");
  box.appendChild(el("div", "empty-title", "FAILED TO LOAD CATALOG.JSON"));
  box.appendChild(el("p", "empty-copy", message));
  wrap.appendChild(box);
  dom.resultsList.replaceChildren(wrap);
}

async function init() {
  readStateFromUrl();
  bindEvents();

  try {
    const res = await fetch("./catalog.json", { cache: "no-store" });
    if (!res.ok) {
      throw new Error(`HTTP ${res.status} while fetching ./catalog.json`);
    }
    state.catalog = await res.json();
    renderMetadata();
    render();
  } catch (err) {
    renderFatalError(err instanceof Error ? err.message : "Unknown error loading catalog.json");
  }
}

init();
