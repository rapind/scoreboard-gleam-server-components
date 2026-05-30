import envoy
import gleam/bit_array
import gleam/int
import gleam/list
import server/broadcast
import server/dotenv
import server/session
import sqlight

pub type ServerContext {
  ServerContext(
    db: sqlight.Connection,
    session: session.Session,
    registry: broadcast.Registry,
  )
}

pub type KeyError {
  MissingSecret
  InvalidSecretEncoding
  InvalidSecretLength(bytes: Int)
}

/// Create a new ServerContext, reading SCOREBOARD_SECRET_KEY_BASE from env.
pub fn new(db: sqlight.Connection) -> Result(ServerContext, KeyError) {
  case load_key() {
    Ok(key) ->
      Ok(ServerContext(
        db:,
        session: session.new(key),
        registry: broadcast.spawn_registry(),
      ))
    Error(error) -> Error(error)
  }
}

/// Create a new ServerContext with a given 32-byte key (for tests).
pub fn new_with_key(
  db db: sqlight.Connection,
  key key: BitArray,
) -> ServerContext {
  ServerContext(
    db:,
    session: session.new(key),
    registry: broadcast.spawn_registry(),
  )
}

pub fn key_error_message(error: KeyError) -> String {
  case error {
    MissingSecret ->
      "SCOREBOARD_SECRET_KEY_BASE is not set (env var, ./.env, or ../.env)"
    InvalidSecretEncoding -> "SCOREBOARD_SECRET_KEY_BASE must be valid base64"
    InvalidSecretLength(bytes) ->
      "SCOREBOARD_SECRET_KEY_BASE must decode to exactly 32 bytes, got "
      <> int.to_string(bytes)
  }
}

/// Env var takes precedence; fallback to ./.env then ../.env.
fn load_key() -> Result(BitArray, KeyError) {
  let secret = case envoy.get("SCOREBOARD_SECRET_KEY_BASE") {
    Ok(b64) -> Ok(b64)
    Error(Nil) -> {
      list.find_map(["./.env", "../.env"], fn(path) {
        dotenv.get(from: path, key: "SCOREBOARD_SECRET_KEY_BASE")
      })
    }
  }
  case secret {
    Error(Nil) -> Error(MissingSecret)
    Ok(b64) ->
      case bit_array.base64_url_decode(b64) {
        Error(Nil) -> Error(InvalidSecretEncoding)
        Ok(key) ->
          case bit_array.byte_size(key) {
            32 -> Ok(key)
            bytes -> Error(InvalidSecretLength(bytes))
          }
      }
  }
}
