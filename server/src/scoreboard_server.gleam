import envoy
import gleam/bit_array
import gleam/bytes_tree
import gleam/erlang/application
import gleam/erlang/process
import gleam/http
import gleam/http/cookie
import gleam/http/request
import gleam/http/response.{type Response}
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/result
import gleam/string
import gleam/uri
import lustre/attribute
import lustre/element
import lustre/element/html
import mist
import server/admin/mount as admin_mount
import server/auth
import server/component_mount
import server/context
import server/public/mount as public_mount
import server/session
import server/transport
import sqlight

pub fn main() -> Nil {
  let assert Ok(db) = sqlight.open("db/scoreboard.db")

  let port = case envoy.get("PORT") {
    Ok(p) ->
      case int.parse(p) {
        Ok(n) -> n
        Error(Nil) -> 8080
      }
    Error(Nil) -> 8080
  }

  case context.new(db) {
    Ok(server_context) -> {
      let assert Ok(_) =
        mist.new(fn(req) {
          handle_request(server_context: server_context, req: req)
        })
        |> mist.port(port)
        |> mist.bind("0.0.0.0")
        |> mist.start()

      io.println("Scoreboard server running on port " <> int.to_string(port))
      process.sleep_forever()
    }
    Error(error) -> io.println_error(context.key_error_message(error))
  }
}

pub fn handle_request(
  server_context server_context: context.ServerContext,
  req req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  case req.method, request.path_segments(req) {
    http.Get, ["lustre-runtime", "lustre-server-component.mjs"] ->
      serve_lustre_runtime_file("lustre-server-component.mjs")

    http.Get, ["lustre-runtime", "lustre-server-component.min.mjs"] ->
      serve_lustre_runtime_file("lustre-server-component.min.mjs")

    http.Get, ["lustre", "ws", "public"] -> ws_public(server_context, req)

    http.Get, ["lustre", "ws", "admin"] -> ws_admin(server_context, req)

    http.Get, ["js", ..] -> serve_client_file(req)

    http.Post, ["sign_in"] -> handle_sign_in_post(server_context, req)

    http.Post, ["sign_out"] -> handle_sign_out(req)

    http.Get, ["sign_out"] -> handle_sign_out(req)

    http.Get, ["admin", ..] -> handle_admin_path(server_context, req)

    http.Get, _ -> serve_public_document(server_context, req)

    _, _ -> not_found()
  }
}

fn serve_client_file(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path_segments = request.path_segments(req)
  let rest = list.drop(path_segments, 1)
  let relative_path = string.join(rest, "/")
  // Only serve .mjs files; reject build artifacts (.erl, .beam, cache, etc.)
  case string.ends_with(relative_path, ".mjs") {
    False -> not_found()
    True ->
      case list.any(rest, fn(s: String) { s == ".." }) {
        True -> not_found()
        False -> serve_client_build_file(relative_path)
      }
  }
}

fn serve_client_build_file(
  relative_path: String,
) -> Response(mist.ResponseData) {
  // Serve from the root of the JS build output so relative imports
  // (e.g. ../gleam_stdlib/…) resolve correctly in the browser.
  let base_dir = "../client/build/dev/javascript/"
  let full_path = base_dir <> relative_path
  case mist.send_file(full_path, offset: 0, limit: option.None) {
    Ok(body) -> {
      let content_type = case
        string.ends_with(relative_path, ".mjs")
        || string.ends_with(relative_path, ".js")
      {
        True -> "text/javascript"
        False -> "application/octet-stream"
      }
      response.new(200)
      |> response.set_header("content-type", content_type)
      |> response.set_body(body)
    }
    Error(error) -> {
      io.println_error(
        "client: failed to serve file: " <> string.inspect(error),
      )
      not_found()
    }
  }
}

fn not_found() -> Response(mist.ResponseData) {
  response.new(404)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("Not found")))
}

fn redirect(to: String) -> Response(mist.ResponseData) {
  response.new(302)
  |> response.set_header("location", to)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
}

fn serve_lustre_runtime_file(filename: String) -> Response(mist.ResponseData) {
  case application.priv_directory("lustre") {
    Ok(dir) -> {
      let path = dir <> "/static/" <> filename
      case mist.send_file(path, offset: 0, limit: option.None) {
        Ok(body) ->
          response.new(200)
          |> response.set_header("content-type", "text/javascript")
          |> response.set_body(body)
        Error(file_error) -> {
          io.println("Cannot serve runtime: " <> string.inspect(file_error))
          response.new(500)
          |> response.set_body(
            mist.Bytes(bytes_tree.from_string("Cannot read runtime")),
          )
        }
      }
    }
    Error(Nil) ->
      response.new(500)
      |> response.set_body(
        mist.Bytes(bytes_tree.from_string("Cannot find Lustre priv directory")),
      )
  }
}

fn ws_public(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case transport.extract_path(req) {
    Ok(p) -> p
    Error(Nil) -> "/"
  }

  transport.ws_handler(
    path,
    public_mount.app(
      server_context.db,
      server_context.registry,
      can_access_admin: check_admin_session(req, server_context) |> result.is_ok,
    ),
  )(req)
}

fn serve_public_document(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = "/" <> string.join(request.path_segments(req), "/")
  let route = "/lustre/ws/public?path=" <> uri.percent_encode(path)
  let theme = resolve_theme(req)
  let can_access_admin =
    check_admin_session(req, server_context) |> result.is_ok

  let html_doc =
    html.html([attribute.attribute("data-theme", theme)], [
      html.head([], [
        html.meta([attribute.attribute("charset", "utf-8")]),
        html.meta([
          attribute.attribute("name", "viewport"),
          attribute.attribute(
            "content",
            "width=device-width, initial-scale=1.0",
          ),
        ]),
        html.link([
          attribute.rel("stylesheet"),
          attribute.href("https://unpkg.com/@knadh/oat/oat.min.css"),
        ]),
        html.script(
          [
            attribute.attribute(
              "src",
              "https://unpkg.com/@knadh/oat/oat.min.js",
            ),
            attribute.attribute("defer", ""),
          ],
          "",
        ),
        html.script([], inline_dark_mode_script),
        html.style([], scoreboard_css),
        html.title([], "Scoreboard"),
      ]),
      html.body([], [
        component_mount.render(
          route:,
          path:,
          shell: "public",
          theme:,
          shadow_assets: shadow_assets(),
          fallback: public_mount.ssr_view(
            db: server_context.db,
            path:,
            can_access_admin:,
          ),
        ),
        html.script(
          [
            attribute.attribute(
              "src",
              "/lustre-runtime/lustre-server-component.mjs",
            ),
            attribute.type_("module"),
          ],
          "",
        ),
        html.script(
          [attribute.type_("module")],
          "import { main } from \"/js/client/client.mjs\";\nmain();",
        ),
      ]),
    ])
    |> element.to_document_string

  response.new(200)
  |> response.set_header("content-type", "text/html; charset=utf-8")
  |> response.set_body(mist.Bytes(bytes_tree.from_string(html_doc)))
}

fn serve_admin_document(
  server_context server_context: context.ServerContext,
  req req: request.Request(mist.Connection),
  path path: String,
) -> Response(mist.ResponseData) {
  let route = "/lustre/ws/admin?path=" <> uri.percent_encode(path)
  let theme = resolve_theme(req)

  let html_doc =
    html.html([attribute.attribute("data-theme", theme)], [
      html.head([], [
        html.meta([attribute.attribute("charset", "utf-8")]),
        html.meta([
          attribute.attribute("name", "viewport"),
          attribute.attribute(
            "content",
            "width=device-width, initial-scale=1.0",
          ),
        ]),
        html.link([
          attribute.rel("stylesheet"),
          attribute.href("https://unpkg.com/@knadh/oat/oat.min.css"),
        ]),
        html.script(
          [
            attribute.attribute(
              "src",
              "https://unpkg.com/@knadh/oat/oat.min.js",
            ),
            attribute.attribute("defer", ""),
          ],
          "",
        ),
        html.script([], inline_dark_mode_script),
        html.style([], scoreboard_css),
        html.title([], "Scoreboard Admin"),
      ]),
      html.body([], [
        component_mount.render(
          route:,
          path:,
          shell: "admin",
          theme:,
          shadow_assets: shadow_assets(),
          fallback: admin_mount.ssr_view(db: server_context.db, path:),
        ),
        html.script(
          [
            attribute.attribute(
              "src",
              "/lustre-runtime/lustre-server-component.mjs",
            ),
            attribute.type_("module"),
          ],
          "",
        ),
        html.script(
          [attribute.type_("module")],
          "import { main } from \"/js/client/client.mjs\";\nmain();",
        ),
      ]),
    ])
    |> element.to_document_string

  response.new(200)
  |> response.set_header("content-type", "text/html; charset=utf-8")
  |> response.set_body(mist.Bytes(bytes_tree.from_string(html_doc)))
}

fn shadow_assets() -> List(element.Element(a)) {
  [
    html.link([
      attribute.rel("stylesheet"),
      attribute.href("https://unpkg.com/@knadh/oat/oat.min.css"),
    ]),
    html.style([], scoreboard_css),
  ]
}

const scoreboard_css = "
:root {
  color-scheme: light;
  --score-ink: #132238;
  --score-muted: #5c6878;
  --score-line: #d7dde5;
  --score-panel: #ffffff;
  --score-bg: #f4f6f8;
  --score-live: #c83b2b;
  --score-win: #116d5b;
  --score-blue: #2764a6;
  --score-gold: #c2871f;
  --score-action: #132238;
  --score-action-foreground: #ffffff;
}

:root[data-theme=\"dark\"] {
  color-scheme: dark;
  --score-ink: #e9eef6;
  --score-muted: #a7b0bf;
  --score-line: #324157;
  --score-panel: #141d2b;
  --score-bg: #0d1320;
  --score-live: #ff7a6b;
  --score-win: #5bd3b4;
  --score-blue: #6aa7ff;
  --score-gold: #f0bd56;
  --score-action: #2f6fbd;
  --score-action-foreground: #ffffff;
  --score-button-bg: #2f6fbd;
}

body {
  margin: 0;
  min-height: 100vh;
  background: var(--score-bg);
  color: var(--score-ink);
  font-family: Inter, ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
}

lustre-server-component {
  display: block;
}

:host {
  display: block;
  color: var(--score-ink);
  --score-button-bg: var(--score-ink);
  font-family: Inter, ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
}

:host([data-shell=\"admin\"]) {
  --score-button-bg: var(--score-action);
}

:host([data-shell=\"admin\"][data-theme=\"dark\"]) {
  --score-button-bg: #2f6fbd;
}

:host-context(html[data-theme=\"dark\"]) {
  color-scheme: dark;
  --score-ink: #e9eef6;
  --score-muted: #a7b0bf;
  --score-line: #324157;
  --score-panel: #141d2b;
  --score-bg: #0d1320;
  --score-live: #ff7a6b;
  --score-win: #5bd3b4;
  --score-blue: #6aa7ff;
  --score-gold: #f0bd56;
  --score-action: #2f6fbd;
  --score-action-foreground: #ffffff;
  --score-button-bg: #2f6fbd;
}

.scoreboard-app {
  max-width: 1180px;
  margin: 0 auto;
  padding: 28px 20px 44px;
}

.page-explainer {
  margin: -8px 0 20px;
}

.page-explainer details {
  background: var(--score-panel);
  border: 1px solid var(--score-line);
  border-left: 4px solid var(--score-blue);
  border-radius: 8px;
}

.page-explainer summary {
  cursor: pointer;
  font-weight: 750;
  list-style: none;
  padding: 12px 14px;
}

.page-explainer summary::-webkit-details-marker {
  display: none;
}

.page-explainer summary::after {
  content: \"+\";
  float: right;
  color: var(--score-muted);
}

.page-explainer details[open] summary::after {
  content: \"-\";
}

.page-explainer ul {
  color: var(--score-muted);
  margin: 0;
  padding: 6px 14px 14px 34px;
}

.page-explainer li + li {
  margin-top: 6px;
}

.nav a.active {
  color: var(--score-ink);
  background: #e6edf5;
}

html[data-theme=\"dark\"] .nav a.active {
  background: #25344a;
}

:host-context(html[data-theme=\"dark\"]) .nav a.active {
  background: #25344a;
}

.theme-switch {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  color: var(--score-muted);
  padding: 7px 10px;
  border-radius: 6px;
  cursor: pointer;
}

.theme-switch input {
  margin: 0;
}

.theme-switch input[type=\"checkbox\"][role=\"switch\"] {
  border-radius: var(--radius-full);
  padding: 0;
}

.theme-icon {
  flex: 0 0 auto;
}

.topbar, .panel, .game-card, .stat-card {
  background: var(--score-panel);
  border: 1px solid var(--score-line);
  border-radius: 8px;
}

.topbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 16px 18px;
  margin-bottom: 20px;
}

.brand {
  display: flex;
  align-items: center;
  gap: 12px;
  font-weight: 750;
}

.brand-mark {
  width: 34px;
  height: 34px;
  border-radius: 8px;
  display: grid;
  place-items: center;
  background: var(--score-blue);
  color: white;
  font-weight: 800;
}

.nav {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.nav a {
  color: var(--score-muted);
  text-decoration: none;
  padding: 7px 10px;
  border-radius: 6px;
}

.panel {
  padding: 18px;
}

h1, h2, h3, p {
  margin-top: 0;
}

h1 {
  font-size: 28px;
  line-height: 1.15;
  margin-bottom: 4px;
}

h2 {
  font-size: 18px;
  line-height: 1.25;
  margin-bottom: 8px;
}

a {
  color: var(--score-blue);
}

.muted {
  color: var(--score-muted);
}

.section-head {
  display: flex;
  justify-content: space-between;
  gap: 12px;
  align-items: end;
  margin-bottom: 14px;
}

.game-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  gap: 12px;
}

.game-card {
  padding: 14px;
}

.team-row, .score-line {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.score {
  font-size: 34px;
  font-weight: 800;
  line-height: 1;
}

.badge {
  display: inline-flex;
  align-items: center;
  min-height: 24px;
  padding: 2px 8px;
  border-radius: 999px;
  background: #eef2f6;
  color: var(--score-muted);
  font-size: 13px;
  font-weight: 650;
}

.badge.live {
  background: #ffe7e2;
  color: var(--score-live);
}

.badge.final {
  background: #e0f3ee;
  color: var(--score-win);
}

html[data-theme=\"dark\"] .badge {
  background: #243248;
}

html[data-theme=\"dark\"] .badge.live {
  background: #44211d;
}

html[data-theme=\"dark\"] .badge.final {
  background: #18362f;
}

/* Shadow DOM equivalents for adopted stylesheets */
:host-context(html[data-theme=\"dark\"]) .badge {
  background: #243248;
}

:host-context(html[data-theme=\"dark\"]) .badge.live {
  background: #44211d;
}

:host-context(html[data-theme=\"dark\"]) .badge.final {
  background: #18362f;
}

.standings-table {
  width: 100%;
  border-collapse: collapse;
}

.standings-table th, .standings-table td {
  padding: 10px 8px;
  border-bottom: 1px solid var(--score-line);
  text-align: left;
}

.standings-table th {
  color: var(--score-muted);
  font-size: 13px;
  font-weight: 700;
}

.layout {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 320px;
  gap: 18px;
  align-items: start;
}

.admin-tools {
  display: grid;
  gap: 10px;
}

.toolbar {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  align-items: center;
}

.toolbar input {
  max-width: 90px;
}

.button-row {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.admin-score-row {
  display: grid;
  grid-template-columns: minmax(7ch, 1fr) 32px 32px 4ch;
  gap: 8px;
  align-items: center;
}

.admin-score-row + .admin-score-row {
  margin-top: 8px;
}

.admin-score-row .score {
  text-align: right;
}

.admin-status-row {
  margin-top: 12px;
}

.score-control {
  min-width: 32px;
  padding-inline: 8px;
}

button, .button-link {
  border-radius: 6px;
  border: 1px solid var(--score-line);
  background: var(--score-button-bg);
  color: white;
  padding: 8px 10px;
  font-weight: 700;
  text-decoration: none;
  cursor: pointer;
}

:host([data-shell=\"admin\"]) button:not(.secondary),
:host([data-shell=\"admin\"]) .button-link:not(.secondary),
.admin-shell button:not(.secondary),
.admin-shell .button-link:not(.secondary) {
  background: var(--score-action);
  background-color: var(--score-action);
  color: var(--score-action-foreground);
}

:host-context(html[data-theme=\"dark\"]) .admin-shell button:not(.secondary),
:host-context(html[data-theme=\"dark\"]) .admin-shell .button-link:not(.secondary) {
  background: #2f6fbd;
  background-color: #2f6fbd;
  color: #ffffff;
}

:host-context(html[data-theme=\"dark\"]) .score-control {
  background: #2f6fbd;
  background-color: #2f6fbd;
  color: #ffffff;
}

:host([data-theme=\"dark\"]) .score-control {
  background: #2f6fbd;
  background-color: #2f6fbd;
  color: #ffffff;
}

button.secondary, .button-link.secondary {
  background: white;
  color: var(--score-ink);
}

:host-context(html[data-theme=\"dark\"]) button.secondary,
:host-context(html[data-theme=\"dark\"]) .button-link.secondary {
  background: #101827;
}

input:not([type=\"checkbox\"]):not([type=\"radio\"]):not([type=\"range\"]):not([type=\"file\"]):not([type=\"color\"]), select, textarea {
  border: 1px solid var(--score-line);
  border-radius: 6px;
  padding: 7px 9px;
}

.card, .team-record-card {
  margin: 0;
}

.team-record-title {
  margin-bottom: 14px;
  color: var(--score-muted);
}

.team-record-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 12px;
  margin: 0;
}

.team-record-grid > div {
  min-width: 0;
  padding: 10px 12px;
  border: 1px solid var(--score-line);
  border-radius: 6px;
  background: var(--score-bg);
}

.team-record-grid dt {
  color: var(--score-muted);
  font-size: 12px;
  font-weight: 700;
}

.team-record-grid dd {
  margin: 2px 0 0;
  font-size: 22px;
  font-weight: 800;
  line-height: 1.1;
}

@media (max-width: 860px) {
  .layout {
    grid-template-columns: 1fr;
  }

  .topbar {
    align-items: flex-start;
    flex-direction: column;
  }

  .team-record-grid {
    grid-template-columns: 1fr;
  }
}
"

const inline_dark_mode_script = "
(function() {
  var match = document.cookie.match(new RegExp('(?:^|; )' + '_scoreboard_device=([^;]*)'));
  var dark = false;
  if (match) {
    var params = new URLSearchParams(match[1]);
    dark = params.get('dark_mode') === '1';
  } else {
    dark = window.matchMedia('(prefers-color-scheme: dark)').matches;
  }
  document.documentElement.dataset.theme = dark ? 'dark' : 'light';
})()
"

fn handle_admin_path(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = "/" <> string.join(request.path_segments(req), "/")

  case path {
    "/admin" -> redirect("/admin/games")
    _ ->
      case check_admin_session(req, server_context) {
        Ok(_) -> serve_admin_document(server_context:, req:, path:)
        Error(Nil) ->
          redirect("/sign_in?return_to=" <> uri.percent_encode(path))
      }
  }
}

fn handle_sign_in_post(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  case mist.read_body(req, max_body_limit: 4096) {
    Ok(req_with_body) -> {
      case bit_array.to_string(req_with_body.body) {
        Ok(body_string) -> process_sign_in_body(server_context, body_string)
        Error(Nil) -> redirect_to_sign_in("/admin/games")
      }
    }
    Error(error) -> {
      io.println_error(
        "sign_in: failed to read body: " <> string.inspect(error),
      )
      redirect_to_sign_in("/admin/games")
    }
  }
}

fn process_sign_in_body(
  server_context: context.ServerContext,
  body_string: String,
) -> Response(mist.ResponseData) {
  case uri.parse_query(body_string) {
    Ok(pairs) -> verify_credentials(server_context, pairs)
    Error(Nil) -> redirect_to_sign_in("/admin/games")
  }
}

fn verify_credentials(
  server_context: context.ServerContext,
  pairs: List(#(String, String)),
) -> Response(mist.ResponseData) {
  let raw_return_to =
    find_pair(pairs, "return_to") |> result.unwrap(or: "/admin/games")
  let return_to = safe_admin_return_to(raw_return_to)

  case find_pair(pairs, "code") {
    Ok(code) ->
      case auth.verify_sign_in_code(db: server_context.db, code:) {
        Ok(user_id) ->
          issue_session(
            server_context: server_context,
            return_to: return_to,
            user_id: user_id,
          )
        Error(Nil) -> redirect_to_sign_in(return_to)
      }
    Error(Nil) -> redirect_to_sign_in(return_to)
  }
}

fn issue_session(
  server_context server_context: context.ServerContext,
  return_to return_to: String,
  user_id user_id: Int,
) -> Response(mist.ResponseData) {
  case session.encode_user_id(user_id:, session: server_context.session) {
    Ok(encoded) ->
      response.new(302)
      |> response.set_header("location", return_to)
      |> response.set_cookie(
        session.session_cookie,
        encoded,
        session_cookie_attributes(),
      )
      |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
    Error(Nil) -> {
      io.println_error("sign_in: failed to encode session cookie")
      response.new(500)
      |> response.set_body(
        mist.Bytes(bytes_tree.from_string("Cannot issue session")),
      )
    }
  }
}

fn handle_sign_out(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case request.get_query(req) {
    Ok(pairs) ->
      find_pair(pairs, "return_to")
      |> result.unwrap(or: "/")
      |> safe_local_path
    Error(Nil) -> "/"
  }

  response.new(302)
  |> response.set_header("location", path)
  |> response.expire_cookie(session.session_cookie, session_cookie_attributes())
  |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
}

fn session_cookie_attributes() -> cookie.Attributes {
  cookie.Attributes(
    max_age: option.None,
    domain: option.None,
    path: option.Some("/"),
    secure: False,
    http_only: True,
    same_site: option.Some(cookie.Lax),
  )
}

fn ws_admin(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case transport.extract_path(req) {
    Ok(p) -> p
    Error(Nil) -> "/admin/games"
  }

  case check_admin_session(req, server_context) {
    Ok(_) ->
      transport.ws_handler(
        path,
        admin_mount.app(server_context.db, server_context.registry),
      )(req)
    Error(Nil) ->
      response.new(403)
      |> response.set_body(mist.Bytes(bytes_tree.from_string("Unauthorized")))
  }
}

fn check_admin_session(
  req: request.Request(mist.Connection),
  server_context: context.ServerContext,
) -> Result(Int, Nil) {
  let cookies = request.get_cookies(req)
  use cookie_value <- result.try(auth.find_session(cookies))
  use user_id <- result.try(session.decode_user_id(
    cookie_value,
    server_context.session,
  ))
  case auth.verify_admin(db: server_context.db, user_id:) {
    True -> Ok(user_id)
    False -> Error(Nil)
  }
}

fn resolve_theme(req: request.Request(mist.Connection)) -> String {
  let cookies = request.get_cookies(req)
  case auth.find_device_cookie(cookies) {
    Ok(value) ->
      case auth.parse_device_dark_mode(value) {
        Ok(True) -> "dark"
        _ -> "light"
      }
    Error(Nil) -> "light"
  }
}

fn redirect_to_sign_in(return_to: String) -> Response(mist.ResponseData) {
  redirect("/sign_in?return_to=" <> uri.percent_encode(return_to))
}

fn find_pair(
  pairs: List(#(String, String)),
  name: String,
) -> Result(String, Nil) {
  list.find_map(pairs, fn(pair: #(String, String)) {
    case pair.0 {
      n if n == name -> Ok(pair.1)
      _ -> Error(Nil)
    }
  })
}

fn safe_admin_return_to(path: String) -> String {
  case path {
    "/admin" -> "/admin/games"
    _ ->
      case string.starts_with(path, "/admin/") {
        True -> path
        _ -> "/admin/games"
      }
  }
}

fn safe_local_path(path: String) -> String {
  case string.starts_with(path, "//") {
    True -> "/"
    _ ->
      case string.starts_with(path, "/") {
        True -> path
        _ -> "/"
      }
  }
}
