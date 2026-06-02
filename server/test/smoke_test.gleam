import generated/proute/admin/pages as admin_pages
import gleam/bit_array
import gleam/erlang/process
import gleam/result
import gleam/string
import gleeunit/should
import mist
import scoreboard_server
import server/admin/mount as admin_mount
import server/admin/pages/games as admin_page
import server/broadcast
import server/context
import server/domain/game as game_domain
import sqlight
import support/test_db

const test_key_b64 = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"

//
// End-to-end smoke tests
//
// These tests exercise the app through public HTTP and WebSocket behavior,
// not through direct page helper calls.
//
// Each test starts a fresh Mist server using the production request handler
// or a close approximation, hits the relevant endpoint, and verifies the
// response.
//
// Public HTTP routes serve a Lustre server component shell with a real SSR
// fallback. The browser runtime takes over after the WebSocket mount.
//

// Port base to avoid collision with auth_test (20_010 .. 20_019).
const port_base = 20_100

//
// Public HTTP page loads
//
// These verify the HTTP-level document shell and fallback content: status 200,
// the correct path attribute, the route attribute, and meaningful page HTML.
//

pub fn games_page_returns_correct_shell_via_http_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, port_base)

  let result = http_get("localhost", port_base, "/games")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(status, 200)
  should.equal(string.contains(body_str, "Scoreboard"), True)
  should.equal(string.contains(body_str, "shadowrootmode=\"open\""), True)
  should.equal(string.contains(body_str, "Toronto Towers"), True)
  should.equal(string.contains(body_str, "path=\"/games\""), True)
  should.equal(
    string.contains(body_str, "route=\"/lustre/ws/public?path=%2Fgames\""),
    True,
  )
}

pub fn home_page_returns_games_entry_via_http_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, port_base + 4)

  let result = http_get("localhost", port_base + 4, "/")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(status, 200)
  should.equal(string.contains(body_str, "Scoreboard"), True)
  should.equal(string.contains(body_str, "Toronto Towers"), True)
  should.equal(string.contains(body_str, "path=\"/\""), True)
  should.equal(
    string.contains(body_str, "route=\"/lustre/ws/public?path=%2F\""),
    True,
  )
}

pub fn game_detail_returns_correct_shell_via_http_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, port_base + 1)

  let result = http_get("localhost", port_base + 1, "/games/1")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(status, 200)
  should.equal(string.contains(body_str, "Game detail"), True)
  should.equal(string.contains(body_str, "Toronto Towers"), True)
  should.equal(string.contains(body_str, "path=\"/games/1\""), True)
  should.equal(
    string.contains(body_str, "route=\"/lustre/ws/public?path=%2Fgames%2F1\""),
    True,
  )
}

pub fn standings_page_returns_correct_shell_via_http_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, port_base + 2)

  let result = http_get("localhost", port_base + 2, "/standings")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(status, 200)
  should.equal(string.contains(body_str, "League table"), True)
  should.equal(string.contains(body_str, "Toronto Towers"), True)
  should.equal(string.contains(body_str, "path=\"/standings\""), True)
  should.equal(
    string.contains(body_str, "route=\"/lustre/ws/public?path=%2Fstandings\""),
    True,
  )
}

pub fn team_page_returns_correct_shell_via_http_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, port_base + 3)

  let result = http_get("localhost", port_base + 3, "/teams/toronto-towers")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(status, 200)
  should.equal(string.contains(body_str, "Toronto Towers"), True)
  should.equal(string.contains(body_str, "Recent games"), True)
  should.equal(
    string.contains(body_str, "path=\"/teams/toronto-towers\""),
    True,
  )
  should.equal(
    string.contains(
      body_str,
      "route=\"/lustre/ws/public?path=%2Fteams%2Ftoronto-towers\"",
    ),
    True,
  )
}

//
// Admin auth boundary smoke coverage, preserved from auth_test.
//
// Existing auth_test.gleam covers:
//   - unauthenticated admin redirect
//   - sign-in with valid/invalid code
//   - authenticated admin document
//   - unauthorized WS admin rejection
//   - authenticated WS admin success
//
// No duplicate coverage added here.
//

//
// Admin mutation visible through a subscribed WebSocket
//
// This smoke test verifies that an Admin Mount score update publishes a live
// update that reaches an open public WebSocket connection subscribed to that
// game. It avoids encoding Lustre runtime messages by driving the server-side
// Admin Mount boundary directly, while the observed update still arrives over
// the public WebSocket.
//

pub fn admin_score_update_reaches_subscribed_public_ws_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let assert Ok(key) = bit_array.base64_url_decode(test_key_b64)
  let ctx = context.new_with_key(db, key)
  let server = production_server_with_context(ctx, port_base + 7)

  let session_result = ws_connect("localhost", port_base + 7, "/games/1")

  case session_result {
    Error(_) -> {
      process.send_exit(to: server.pid)
      panic as "expected public WebSocket connection"
    }
    Ok(session) -> {
      let initial_result = ws_read_some(session, 8)
      let mutation_result = case initial_result {
        Ok(_) -> publish_admin_score_update(db, ctx.registry)
        Error(_) -> Error(Nil)
      }
      let after_result = case mutation_result {
        Ok(Nil) -> ws_read_some(session, 4)
        Error(Nil) -> Error("admin score update failed")
      }

      ws_close(session)
      process.send_exit(to: server.pid)

      let assert Ok(initial) = initial_result
      should.equal(string.contains(initial, "Toronto Towers"), True)
      should.equal(mutation_result, Ok(Nil))

      let assert Ok(after) = after_result
      should.equal(string.contains(after, "99"), True)
      should.equal(string.contains(after, "Final"), True)
    }
  }
}

fn publish_admin_score_update(
  db: sqlight.Connection,
  registry: broadcast.Registry,
) -> Result(Nil, Nil) {
  let app = admin_mount.app(db, registry)
  let #(model, _effect) = app.init("/admin/games")
  use teams <- result.try(admin_page.list_teams_data(db))
  use games <- result.try(admin_page.list_admin_games_data(db:))
  let #(loaded, _effect) =
    app.update(
      model,
      admin_mount.PageMsg(
        admin_pages.AdminGamesMsg(admin_page.GamesLoaded(games:, teams:)),
      ),
    )
  let #(_updated, _effect) =
    app.update(
      loaded,
      admin_mount.PageMsg(
        admin_pages.AdminGamesMsg(
          admin_page.ScoreUpdated(game_domain.AdminGame(
            id: 1,
            home_code: "TOR",
            away_code: "MTL",
            home_score: 99,
            away_score: 0,
            status: game_domain.Final,
          )),
        ),
      ),
    )
  Ok(Nil)
}

//
// Server helpers
//

fn production_server(db: sqlight.Connection, port: Int) {
  let assert Ok(key) = bit_array.base64_url_decode(test_key_b64)
  let ctx = context.new_with_key(db, key)
  let assert Ok(server) =
    mist.new(fn(req) {
      scoreboard_server.handle_request(server_context: ctx, req: req)
    })
    |> mist.port(port)
    |> mist.bind("localhost")
    |> mist.start()
  server
}

fn production_server_with_context(ctx: context.ServerContext, port: Int) {
  let assert Ok(server) =
    mist.new(fn(req) {
      scoreboard_server.handle_request(server_context: ctx, req: req)
    })
    |> mist.port(port)
    |> mist.bind("localhost")
    |> mist.start()
  server
}

//
// FFI
//

@external(erlang, "http_client_ffi", "get")
fn http_get(
  host: String,
  port: Int,
  path: String,
) -> Result(#(Int, List(#(BitArray, BitArray)), BitArray), String)

@external(erlang, "ws_client_ffi", "connect")
fn ws_connect(
  host: String,
  port: Int,
  path: String,
) -> Result(WsSession, String)

@external(erlang, "ws_client_ffi", "read_some")
fn ws_read_some(session: WsSession, count: Int) -> Result(String, String)

@external(erlang, "ws_client_ffi", "close")
fn ws_close(session: WsSession) -> Nil

//
// Opaque WS session type
//

pub type WsSession
