import gleam/bit_array
import gleam/crypto
import gleam/dynamic/decode
import gleam/list
import gleam/result
import gleam/string
import server/session
import sqlight.{type Connection}

const secret_key = "scoreboard-demo-secret"

/// Find the _scoreboard_session cookie value from a parsed cookie list.
pub fn find_session(cookies: List(#(String, String))) -> Result(String, Nil) {
  list.find_map(cookies, fn(pair: #(String, String)) {
    case pair.0 {
      n if n == session.session_cookie -> Ok(pair.1)
      _ -> Error(Nil)
    }
  })
}

/// Find the _scoreboard_device cookie value from a parsed cookie list.
pub fn find_device_cookie(
  cookies: List(#(String, String)),
) -> Result(String, Nil) {
  list.find_map(cookies, fn(pair: #(String, String)) {
    case pair.0 {
      n if n == session.device_cookie -> Ok(pair.1)
      _ -> Error(Nil)
    }
  })
}

/// Determine dark mode preference from a parsed device cookie value.
/// Returns True for dark, False for light, or None if not present.
pub fn parse_device_dark_mode(device_value: String) -> Result(Bool, Nil) {
  use pairs <- result.try(session.parse_query(device_value))
  case session.require_version(pairs) {
    Ok(Nil) -> {
      use #(_, dark_str) <- result.try(
        list.find_map(pairs, fn(p) {
          case p.0 {
            "dark_mode" -> Ok(p)
            _ -> Error(Nil)
          }
        }),
      )
      case dark_str {
        "1" -> Ok(True)
        "0" -> Ok(False)
        _ -> Error(Nil)
      }
    }
    Error(Nil) -> Error(Nil)
  }
}

pub fn verify_sign_in_code(
  db db: Connection,
  code code: String,
) -> Result(Int, Nil) {
  case
    sqlight.query(
      "SELECT id, email, sign_in_code_hash FROM users WHERE role = 'admin' LIMIT 1",
      on: db,
      with: [],
      expecting: {
        use id <- decode.field(0, decode.int)
        use email <- decode.field(1, decode.string)
        use hash <- decode.field(2, decode.string)
        decode.success(#(id, email, hash))
      },
    )
  {
    Ok([#(user_id, email, stored_hash)]) ->
      case verify_hash(stored_hash:, scope: email, code:) {
        True -> Ok(user_id)
        False -> Error(Nil)
      }
    _ -> Error(Nil)
  }
}

pub fn verify_admin(db db: Connection, user_id user_id: Int) -> Bool {
  case
    sqlight.query(
      "SELECT 1 FROM users WHERE id = ?1 AND role = 'admin'",
      on: db,
      with: [sqlight.int(user_id)],
      expecting: {
        use one <- decode.field(0, decode.int)
        decode.success(one)
      },
    )
  {
    Ok([_, ..]) -> True
    _ -> False
  }
}

fn verify_hash(
  stored_hash stored_hash: String,
  scope scope: String,
  code code: String,
) -> Bool {
  case parse_hash(stored_hash) {
    Ok(expected) -> {
      let input = normalize(scope) <> ":" <> normalize(code)
      let actual =
        crypto.hmac(
          bit_array.from_string(input),
          crypto.Sha256,
          bit_array.from_string(secret_key),
        )
      crypto.secure_compare(actual, expected)
    }
    Error(Nil) -> False
  }
}

fn normalize(value: String) -> String {
  value |> string.trim |> string.uppercase
}

fn parse_hash(stored: String) -> Result(BitArray, Nil) {
  case string.split(stored, "$") {
    ["", "runtime-sign-in-code-hmac-sha256", "v=1", hash] ->
      bit_array.base64_url_decode(hash)
    _ -> Error(Nil)
  }
}
