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
    // Find the nearest anchor element
    let target = e.target.closest("a");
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
