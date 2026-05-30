//// Encrypted/authenticated session cookie helpers.
////
//// Uses AES-256-GCM via Erlang/OTP crypto through a tiny FFI module.
//// Cookie value format: v1.<iv_b64url>.<cipher_b64url>.<tag_b64url>
//// Payload format: query-style KV pairs, e.g. v=1&user_id=42
//// AAD binds purpose/version: _scoreboard_session:v1

import gleam/bit_array
import gleam/int
import gleam/list
import gleam/result
import gleam/string

pub const session_cookie = "_scoreboard_session"

pub const device_cookie = "_scoreboard_device"

const session_aad = "_scoreboard_session:v1"

const session_version = "v1"

pub type Session {
  Session(key: BitArray)
}

type Encrypted {
  Encrypted(iv: BitArray, ciphertext: BitArray, tag: BitArray)
}

/// Create a new session from a 32-byte key.
pub fn new(key: BitArray) -> Session {
  Session(key:)
}

/// Build a session cookie value: encrypt payload into versioned envelope.
fn encode(
  payload payload: String,
  session session: Session,
) -> Result(String, Nil) {
  let plaintext = bit_array.from_string(payload)
  let aad = bit_array.from_string(session_aad)
  case encrypt(session.key, plaintext, aad) {
    Ok(encrypted) -> {
      let iv_b64 = bit_array.base64_url_encode(encrypted.iv, False)
      let cipher_b64 = bit_array.base64_url_encode(encrypted.ciphertext, False)
      let tag_b64 = bit_array.base64_url_encode(encrypted.tag, False)
      Ok(
        session_version <> "." <> iv_b64 <> "." <> cipher_b64 <> "." <> tag_b64,
      )
    }
    Error(Nil) -> Error(Nil)
  }
}

/// Decrypt and verify a session cookie value.
fn decode(
  encoded encoded: String,
  session session: Session,
) -> Result(String, Nil) {
  let parts = string.split(encoded, ".")
  case parts {
    [version, iv_b64, cipher_b64, tag_b64] if version == session_version -> {
      use iv <- result.try(bit_array.base64_url_decode(iv_b64))
      use ciphertext <- result.try(bit_array.base64_url_decode(cipher_b64))
      use tag <- result.try(bit_array.base64_url_decode(tag_b64))
      let aad = bit_array.from_string(session_aad)
      let data = Encrypted(iv:, ciphertext:, tag:)
      use plaintext <- result.try(decrypt(session.key, data, aad))
      bit_array.to_string(plaintext)
    }
    _ -> Error(Nil)
  }
}

/// Decode user_id from an encrypted session cookie value.
pub fn decode_user_id(
  encoded encoded: String,
  session session: Session,
) -> Result(Int, Nil) {
  use payload <- result.try(decode(encoded: encoded, session: session))
  use pairs <- result.try(parse_query(payload))
  case require_version(pairs) {
    Ok(Nil) -> {
      use #(_, user_id_str) <- result.try(
        list.find_map(pairs, fn(p) {
          case p.0 {
            "user_id" -> Ok(p)
            _ -> Error(Nil)
          }
        }),
      )
      int.parse(user_id_str)
    }
    Error(Nil) -> Error(Nil)
  }
}

/// Build the encrypted session cookie value for a user_id.
pub fn encode_user_id(
  user_id user_id: Int,
  session session: Session,
) -> Result(String, Nil) {
  encode(payload: "v=1&user_id=" <> int.to_string(user_id), session: session)
}

/// Parse a query-style string into key-value pairs.
/// e.g. "v=1&dark_mode=1" -> [Ok(#("v", "1")), Ok(#("dark_mode", "1"))]
pub fn parse_query(query: String) -> Result(List(#(String, String)), Nil) {
  case query {
    "" -> Ok([])
    _ ->
      query
      |> string.split("&")
      |> list.map(fn(pair) {
        case string.split(pair, "=") {
          [k, v] -> Ok(#(k, v))
          _ -> Error(Nil)
        }
      })
      |> result.all
  }
}

pub fn require_version(pairs: List(#(String, String))) -> Result(Nil, Nil) {
  case list.key_find(pairs, "v") {
    Ok("1") -> Ok(Nil)
    _ -> Error(Nil)
  }
}

@external(erlang, "session_crypto_ffi", "encrypt")
fn encrypt(
  key: BitArray,
  plaintext: BitArray,
  aad: BitArray,
) -> Result(Encrypted, Nil)

@external(erlang, "session_crypto_ffi", "decrypt")
fn decrypt(
  key: BitArray,
  encrypted: Encrypted,
  aad: BitArray,
) -> Result(BitArray, Nil)
