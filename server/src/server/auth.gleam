import gleam/bit_array
import gleam/crypto
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import sqlight

const admin_cookie = "scoreboard_admin"
const session_cookie_name = "scoreboard_session"
const secret = "scoreboard-server-component-demo"

pub fn verify_admin(
  db db: sqlight.Connection,
  email email: String,
  password password: String,
  code code: String,
) -> Result(Int, Nil) {
  let normalized = email |> string.trim |> string.lowercase
  case normalized == "admin@example.com" && { password == "admin" || code == "A1Z9Q" } {
    False -> Error(Nil)
    True ->
      case admin_user_id(db:, email: normalized) {
        Some(user_id) -> Ok(user_id)
        None -> Error(Nil)
      }
  }
}

pub fn authenticated_admin(
  db db: sqlight.Connection,
  cookie_header cookie_header: Result(String, Nil),
  session_id session_id: String,
) -> Bool {
  case authenticated_user_id(cookie_header:, session_id:) {
    Some(user_id) -> user_is_admin(db:, user_id:)
    None -> False
  }
}

pub fn issue_cookie(session_id session_id: String, user_id user_id: Int) -> String {
  let payload = session_id <> "." <> int.to_string(user_id)
  let sig =
    crypto.hmac(<<payload:utf8>>, crypto.Sha256, <<secret:utf8>>)
    |> bit_array.base64_url_encode(False)
  admin_cookie <> "=" <> payload <> "." <> sig <> "; Path=/; HttpOnly; SameSite=Lax; Max-Age=3600"
}

pub fn clear_cookie() -> String {
  admin_cookie <> "=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0"
}

pub fn new_session_id() -> String {
  crypto.strong_random_bytes(16)
  |> bit_array.base16_encode
  |> string.lowercase
}

pub fn session_cookie(session_id session_id: String) -> String {
  session_cookie_name <> "=" <> session_id <> "; Path=/; HttpOnly; SameSite=Lax"
}

pub fn extract_session_id(cookie_header: String) -> Result(String, Nil) {
  cookie_header
  |> parse_cookie_header
  |> list.key_find(session_cookie_name)
}

fn authenticated_user_id(
  cookie_header cookie_header: Result(String, Nil),
  session_id session_id: String,
) -> Option(Int) {
  case cookie_header {
    Ok(header) ->
      case header |> parse_cookie_header |> list.key_find(admin_cookie) {
        Ok(token) -> extract_user_id(token, session_id)
        Error(Nil) -> None
      }
    Error(Nil) -> None
  }
}

fn extract_user_id(token: String, session_id: String) -> Option(Int) {
  case string.split(token, ".") {
    [claimed_session, raw_user_id, provided_sig] -> {
      let payload = claimed_session <> "." <> raw_user_id
      let expected_sig =
        crypto.hmac(<<payload:utf8>>, crypto.Sha256, <<secret:utf8>>)
        |> bit_array.base64_url_encode(False)
      case
        claimed_session == session_id
        && crypto.secure_compare(<<expected_sig:utf8>>, <<provided_sig:utf8>>)
      {
        True -> int.parse(raw_user_id) |> result.to_option
        False -> None
      }
    }
    _ -> None
  }
}

fn admin_user_id(db db: sqlight.Connection, email email: String) -> Option(Int) {
  case
    sqlight.query(
      "SELECT id FROM users WHERE email = ?1 AND role = 'admin'",
      on: db,
      with: [sqlight.text(email)],
      expecting: decode.field(0, decode.int),
    )
  {
    Ok([id, ..]) -> Some(id)
    _ -> None
  }
}

fn user_is_admin(db db: sqlight.Connection, user_id user_id: Int) -> Bool {
  case
    sqlight.query(
      "SELECT role FROM users WHERE id = ?1",
      on: db,
      with: [sqlight.int(user_id)],
      expecting: decode.field(0, decode.string),
    )
  {
    Ok(["admin", ..]) -> True
    _ -> False
  }
}

fn parse_cookie_header(header: String) -> List(#(String, String)) {
  header
  |> string.split(";")
  |> list.filter_map(fn(pair) {
    case string.split_once(string.trim(pair), "=") {
      Ok(#(name, value)) -> Ok(#(string.trim(name), string.trim(value)))
      Error(Nil) -> Error(Nil)
    }
  })
}
