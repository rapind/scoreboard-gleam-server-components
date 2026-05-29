import gleam/bit_array
import gleam/crypto
import gleam/dynamic/decode
import gleam/int
import gleam/list
import gleam/string
import sqlight.{type Connection}

const secret_key = "scoreboard-demo-secret"

pub fn generate_secret() -> String {
  crypto.strong_random_bytes(32)
  |> bit_array.base64_url_encode(False)
}

pub fn sign_session(user_id user_id: Int, secret secret: String) -> String {
  let user_id_bytes = bit_array.from_string(int.to_string(user_id))
  crypto.sign_message(
    user_id_bytes,
    bit_array.from_string(secret),
    crypto.Sha256,
  )
}

pub fn verify_session(
  signed signed: String,
  secret secret: String,
) -> Result(Int, Nil) {
  case crypto.verify_signed_message(signed, bit_array.from_string(secret)) {
    Ok(payload) -> {
      case bit_array.to_string(payload) {
        Ok(str) ->
          case int.parse(str) {
            Ok(id) -> Ok(id)
            Error(Nil) -> Error(Nil)
          }
        Error(Nil) -> Error(Nil)
      }
    }
    Error(Nil) -> Error(Nil)
  }
}

pub fn parse_cookie_header(header: String) -> List(#(String, String)) {
  header
  |> string.split(";")
  |> list.map(string.trim)
  |> list.filter_map(fn(pair: String) {
    case string.split(pair, "=") {
      [key, value, ..] -> Ok(#(key, value))
      _ -> Error(Nil)
    }
  })
}

pub fn find_session(cookies: List(#(String, String))) -> Result(String, Nil) {
  list.find_map(cookies, fn(pair: #(String, String)) {
    case pair.0 {
      "admin_session" -> Ok(pair.1)
      _ -> Error(Nil)
    }
  })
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
