import gleam/bit_array
import gleam/erlang/process
import gleam/list
import gleam/result
import gleam/string
import gleeunit/should
import mist
import scoreboard_server
import server/auth
import server/context
import server/session
import sqlight
import support/test_db

//
// Unit tests
//

const test_key_b64 = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"

fn test_session() -> session.Session {
  let assert Ok(key) = bit_array.base64_url_decode(test_key_b64)
  session.new(key)
}

pub fn encode_and_decode_user_id_test() -> Nil {
  let sess = test_session()
  let assert Ok(encoded) = session.encode_user_id(user_id: 42, session: sess)
  should.equal(session.decode_user_id(encoded, sess), Ok(42))
}

pub fn decode_rejects_tampered_test() -> Nil {
  let sess = test_session()
  let assert Ok(encoded) = session.encode_user_id(user_id: 42, session: sess)
  let tampered = encoded <> "x"
  should.equal(session.decode_user_id(tampered, sess), Error(Nil))
}

pub fn decode_wrong_key_test() -> Nil {
  let sess = test_session()
  let assert Ok(encoded) = session.encode_user_id(user_id: 42, session: sess)
  // A different 32-byte key: like the zero key but last byte flipped to 1
  let other_key = <<
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
  >>
  let other_sess = session.new(other_key)
  should.equal(session.decode_user_id(encoded, other_sess), Error(Nil))
}

pub fn find_session_test() -> Nil {
  let cookies = [#("other", "val"), #(session.session_cookie, "encrypted_val")]
  should.equal(auth.find_session(cookies), Ok("encrypted_val"))
}

pub fn find_session_missing_test() -> Nil {
  let cookies = [#("other", "val")]
  should.equal(auth.find_session(cookies), Error(Nil))
}

pub fn find_device_cookie_test() -> Nil {
  let cookies = [#("other", "val"), #(session.device_cookie, "v=1&dark_mode=1")]
  should.equal(auth.find_device_cookie(cookies), Ok("v=1&dark_mode=1"))
}

pub fn find_device_cookie_missing_test() -> Nil {
  let cookies = [#("other", "val")]
  should.equal(auth.find_device_cookie(cookies), Error(Nil))
}

pub fn parse_device_dark_mode_1_test() -> Nil {
  should.equal(auth.parse_device_dark_mode("v=1&dark_mode=1"), Ok(True))
}

pub fn parse_device_dark_mode_0_test() -> Nil {
  should.equal(auth.parse_device_dark_mode("v=1&dark_mode=0"), Ok(False))
}

pub fn parse_device_dark_mode_missing_test() -> Nil {
  should.equal(auth.parse_device_dark_mode("v=1"), Error(Nil))
}

pub fn parse_device_dark_mode_malformed_test() -> Nil {
  should.equal(auth.parse_device_dark_mode("not-query-format"), Error(Nil))
}

pub fn parse_device_dark_mode_rejects_wrong_version_test() -> Nil {
  should.equal(auth.parse_device_dark_mode("v=2&dark_mode=1"), Error(Nil))
}

pub fn verify_admin_with_admin_user_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  should.equal(auth.verify_admin(db:, user_id: 1), True)
}

pub fn verify_admin_with_nonexistent_user_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  should.equal(auth.verify_admin(db:, user_id: 999), False)
}

pub fn verify_sign_in_code_with_valid_code_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let result = auth.verify_sign_in_code(db:, code: "A1Z9Q")
  should.equal(result, Ok(1))
}

pub fn verify_sign_in_code_with_wrong_code_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let result = auth.verify_sign_in_code(db:, code: "WRONG")
  should.equal(result, Error(Nil))
}

//
// Production handler integration tests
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

fn extract_cookie_value(
  sign_in_headers: List(#(BitArray, BitArray)),
) -> String {
  let cookie_str =
    find_header(sign_in_headers, "set-cookie")
    |> result.unwrap(or: "")
  case string.split(cookie_str, ";") {
    [first, ..] ->
      case string.split(first, "=") {
        [_, value, ..] -> value
        _ -> ""
      }
    _ -> ""
  }
}

fn sign_in(port: Int) -> String {
  let assert Ok(#(_, headers, _)) =
    http_post_form(
      "localhost",
      port,
      "/sign_in",
      "code=A1Z9Q&return_to=%2Fadmin%2Fgames",
    )
  extract_cookie_value(headers)
}

pub fn unauthenticated_admin_redirects_to_sign_in_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_010)

  let result = http_get("localhost", 20_010, "/admin/games")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(string.contains(location, "/sign_in?return_to="), True)
}

pub fn unauthenticated_admin_home_redirects_to_sign_in_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_010 + 40)

  let result = http_get("localhost", 20_010 + 40, "/admin")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(string.contains(location, "return_to=%2Fadmin"), True)
}

pub fn sign_in_with_valid_code_sets_cookie_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_011)

  let result =
    http_post_form(
      "localhost",
      20_011,
      "/sign_in",
      "code=A1Z9Q&return_to=%2Fadmin%2Fgames",
    )
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let cookie = find_header(headers, "set-cookie") |> result.unwrap(or: "")
  should.equal(string.starts_with(cookie, session.session_cookie <> "="), True)
}

pub fn sign_in_with_invalid_code_redirects_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_012)

  let result =
    http_post_form(
      "localhost",
      20_012,
      "/sign_in",
      "code=WRONG&return_to=%2Fadmin%2Fgames",
    )
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(string.starts_with(location, "/sign_in?return_to="), True)
}

pub fn sign_in_with_return_to_not_admin_falls_back_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_013)

  let result =
    http_post_form(
      "localhost",
      20_013,
      "/sign_in",
      "code=A1Z9Q&return_to=%2Fevil.com",
    )
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(location, "/admin/games")
}

pub fn sign_in_with_admin_home_return_to_is_allowed_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_013 + 40)

  let result =
    http_post_form(
      "localhost",
      20_013 + 40,
      "/sign_in",
      "code=A1Z9Q&return_to=%2Fadmin",
    )
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(location, "/admin")
}

pub fn sign_out_clears_cookie_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_014)

  let result =
    http_post_form("localhost", 20_014, "/sign_out?return_to=%2F", "")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let cookie = find_header(headers, "set-cookie") |> result.unwrap(or: "")
  should.equal(string.contains(cookie, "Max-Age=0"), True)
}

pub fn unauthenticated_ws_admin_rejected_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_015)

  let result =
    http_get("localhost", 20_015, "/lustre/ws/admin?path=%2Fadmin%2Fgames")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, _body)) = result
  should.equal(status, 403)
}

pub fn authorized_admin_document_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_016)
  let cookie_value = sign_in(20_016)

  let result =
    http_get_with_cookie("localhost", 20_016, "/admin/games", cookie_value)
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  should.equal(status, 200)
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(string.contains(body_str, "Scoreboard Admin"), True)
  should.equal(string.contains(body_str, "shadowrootmode=\"open\""), True)
  should.equal(string.contains(body_str, "Score desk"), True)
}

pub fn authorized_admin_not_found_document_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_016 + 20)
  let cookie_value = sign_in(20_016 + 20)

  let result =
    http_get_with_cookie(
      "localhost",
      20_016 + 20,
      "/admin/does-not-exist",
      cookie_value,
    )
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, body)) = result
  should.equal(status, 200)
  let body_str = bit_array.to_string(body) |> result.unwrap(or: "")
  should.equal(string.contains(body_str, "Scoreboard Admin"), True)
  should.equal(string.contains(body_str, "Not found"), True)
}

pub fn unauthorized_admin_document_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_017)

  let result = http_get("localhost", 20_017, "/admin/games")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(string.contains(location, "/sign_in?return_to="), True)
}

pub fn protocol_relative_redirect_blocked_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_018)
  let _cookie_value = sign_in(20_018)

  let result =
    http_post_form("localhost", 20_018, "/sign_out", "return_to=%2F%2Fevil.com")
  process.send_exit(to: server.pid)

  let assert Ok(#(status, headers, _body)) = result
  should.equal(status, 302)
  let location = find_header(headers, "location") |> result.unwrap(or: "")
  should.equal(location, "/")
}

pub fn authorized_ws_admin_succeeds_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let server = production_server(db, 20_019)
  let cookie_value = sign_in(20_019)

  let result =
    ws_connect_cookie(
      "localhost",
      20_019,
      "%2Fadmin%2Fgames",
      session.session_cookie,
      cookie_value,
    )
  process.send_exit(to: server.pid)

  let assert Ok(#(status, _headers, _body)) = result
  should.equal(status, 101)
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

@external(erlang, "http_client_ffi", "post_form")
fn http_post_form(
  host: String,
  port: Int,
  path: String,
  body: String,
) -> Result(#(Int, List(#(BitArray, BitArray)), BitArray), String)

@external(erlang, "http_client_ffi", "get_with_cookie")
fn http_get_with_cookie(
  host: String,
  port: Int,
  path: String,
  cookie_value: String,
) -> Result(#(Int, List(#(BitArray, BitArray)), BitArray), String)

@external(erlang, "http_client_ffi", "ws_connect_with_cookie")
fn ws_connect_cookie(
  host: String,
  port: Int,
  path: String,
  cookie_name: String,
  cookie_value: String,
) -> Result(#(Int, List(#(BitArray, BitArray)), BitArray), String)

//
// Helpers
//

fn find_header(
  headers: List(#(BitArray, BitArray)),
  name: String,
) -> Result(String, Nil) {
  let lower_name = string.lowercase(name)
  list.find_map(headers, fn(header: #(BitArray, BitArray)) {
    let header_name = bit_array.to_string(header.0) |> result.unwrap(or: "")
    case string.lowercase(header_name) == lower_name {
      True ->
        bit_array.to_string(header.1)
        |> result.map_error(fn(_) { Nil })
      False -> Error(Nil)
    }
  })
}
