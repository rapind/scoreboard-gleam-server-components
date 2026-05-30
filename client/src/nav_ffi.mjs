/// Find the first lustre-server-component element on the page.
export function find_element() {
  return document.querySelector("lustre-server-component");
}

/// Read the `route` attribute from the element.
export function get_route(element) {
  return element.getAttribute("route") || "";
}

/// Read the current path from `location.pathname`.
export function get_location_path() {
  return window.location.pathname;
}

/// Update browser history and set the element's path attribute.
export function navigate_to(href) {
  const path = href.startsWith("/") ? href : "/" + href;
  history.pushState(null, "", path);
  const el = find_element();
  if (el) el.setAttribute("path", path);
}

/// Set up a global click listener that calls `callback(href)` for intercepted links.
/// The callback returns `true` if the link was intercepted (prevents default).
export function add_click_listener(callback) {
  document.addEventListener("click", function (e) {
    const target = findAnchor(e);
    if (!target) return;

    // Ignore modified clicks, external links, downloads, targeted links, hash-only
    if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    if (target.getAttribute("download") !== null) return;
    if (target.getAttribute("target") === "_blank") return;
    if (target.host !== window.location.host) return;
    if (target.getAttribute("href") === "#" || target.getAttribute("href")?.startsWith("#")) return;

    const href = target.getAttribute("href");
    if (!href || href.startsWith("#")) return;
    if (href.startsWith("http://") || href.startsWith("https://")) return;
    if (href.startsWith("//")) return;

    // Let the callback decide whether to intercept
    if (callback(href)) {
      e.preventDefault();
    }
  });
}

function findAnchor(e) {
  const path = typeof e.composedPath === "function" ? e.composedPath() : [];
  for (const el of path) {
    if (el && el.tagName === "A") return el;
  }
  return e.target.closest ? e.target.closest("a") : null;
}

/// Listen for popstate (back/forward).
export function add_popstate_listener(callback) {
  window.addEventListener("popstate", function () {
    callback(window.location.pathname);
  });
}

/// Set the path attribute on the server component element.
export function set_path(element, path) {
  element.setAttribute("path", path);
}

// ---------------------------------------------------------------------------
// Dark / light theme toggle
// ---------------------------------------------------------------------------

const DEVICE_COOKIE_NAME = "_scoreboard_device";
const wiredThemeSwitches = new WeakSet();

function setCookie(name, value, days) {
  const expires = days
    ? "; expires=" + new Date(Date.now() + days * 864e5).toUTCString()
    : "";
  document.cookie = name + "=" + value + "; Path=/; SameSite=Lax" + expires;
}

function getCookie(name) {
  const match = document.cookie.match(new RegExp("(?:^|; )" + name + "=([^;]*)"));
  return match ? decodeURIComponent(match[1]) : null;
}

function readDeviceDarkMode() {
  const raw = getCookie(DEVICE_COOKIE_NAME);
  if (!raw) {
    return window.matchMedia("(prefers-color-scheme: dark)").matches;
  }
  const params = new URLSearchParams(raw);
  return params.get("dark_mode") === "1";
}

function writeDeviceDarkMode(dark) {
  const value = "v=1&dark_mode=" + (dark ? "1" : "0");
  setCookie(DEVICE_COOKIE_NAME, value, 365);
}

function findThemeSwitches() {
  const results = [];
  function walk(root) {
    if (root.querySelectorAll) {
      root.querySelectorAll(".theme-switch input[type='checkbox']").forEach((el) => {
        wireThemeSwitch(el);
        results.push(el);
      });
    }
    // Walk into shadow roots of server components
    if (root.querySelectorAll) {
      root.querySelectorAll("lustre-server-component").forEach((c) => {
        if (c.shadowRoot) walk(c.shadowRoot);
      });
    }
  }
  walk(document);
  return results;
}

function wireThemeSwitch(input) {
  if (wiredThemeSwitches.has(input)) return;
  wiredThemeSwitches.add(input);
  input.addEventListener("change", function () {
    writeDeviceDarkMode(input.checked);
    applyTheme(input.checked);
  });
}

function applyTheme(dark) {
  const theme = dark ? "dark" : "light";
  document.documentElement.dataset.theme = theme;
  document.querySelectorAll("lustre-server-component").forEach((component) => {
    component.dataset.theme = theme;
    if (component.dataset.shell === "admin" && dark) {
      component.style.setProperty("--score-button-bg", "#2f6fbd");
    } else {
      component.style.removeProperty("--score-button-bg");
    }
    syncAdminScoreControls(component, dark);
  });
  findThemeSwitches().forEach((cb) => { cb.checked = dark; });
  document.querySelectorAll(".dark-mode-toggle").forEach((btn) => {
    const label = dark ? "Light" : "Dark";
    btn.textContent = label;
    btn.setAttribute("data-theme-label", label);
    btn.setAttribute("aria-label", "Toggle " + label + " mode");
  });
}

function syncAdminScoreControls(component, dark) {
  if (component.dataset.shell !== "admin" || !component.shadowRoot) return;
  component.shadowRoot.querySelectorAll(".score-control").forEach((button) => {
    if (dark) {
      button.style.backgroundColor = "#2f6fbd";
      button.style.color = "#ffffff";
    } else {
      button.style.removeProperty("background-color");
      button.style.removeProperty("color");
    }
  });
}

function syncThemeControls() {
  applyTheme(readDeviceDarkMode());
}

function observeThemeControls() {
  let observed = false;
  const tryObserve = () => {
    const component = find_element();
    if (!component || !component.shadowRoot) return;
    syncThemeControls();
    if (!observed) {
      new MutationObserver(syncThemeControls).observe(component.shadowRoot, {
        childList: true,
        subtree: true,
      });
      observed = true;
    }
  };
  tryObserve();
  let attempts = 0;
  const timer = setInterval(() => {
    attempts += 1;
    tryObserve();
    if (observed || attempts > 30) clearInterval(timer);
  }, 100);
}

function toggleDarkMode() {
  const current = readDeviceDarkMode();
  const next = !current;
  writeDeviceDarkMode(next);
  applyTheme(next);
}

document.addEventListener("change", function (e) {
  const path = typeof e.composedPath === "function" ? e.composedPath() : [];
  for (const el of path) {
    if (
      el instanceof HTMLInputElement &&
      el.type === "checkbox" &&
      el.closest &&
      el.closest(".theme-switch")
    ) {
      writeDeviceDarkMode(el.checked);
      applyTheme(el.checked);
      return;
    }
  }
});

// Handle clicks on the legacy dark-mode-toggle button. Theme-switch inputs are
// wired directly because checkbox `change` does not reliably escape shadow DOM.
document.addEventListener("click", function (e) {
  // composedPath() reaches into shadow DOM if the toggle is inside one
  const path = typeof e.composedPath === "function" ? e.composedPath() : [];
  for (let el of path) {
    if (el instanceof HTMLInputElement && el.type === "checkbox") return;
  }
  for (let el of path) {
    if (el.classList && el.classList.contains("dark-mode-toggle")) {
      toggleDarkMode();
      e.preventDefault();
      return;
    }
  }
});

// Listen for system preference changes (update device cookie + theme)
if (typeof window.matchMedia === "function") {
  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", function (e) {
    // Only apply system preference if no explicit device cookie is set
    if (!getCookie(DEVICE_COOKIE_NAME)) {
      applyTheme(e.matches);
    }
  });
}

observeThemeControls();
