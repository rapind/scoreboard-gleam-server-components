//// Application configuration.
////
//// App code reads configuration through this module. Local `.env` files are a
//// development convenience loaded into the process environment first; after
//// that, all reads go through `envoy`.

import dotenv_gleam
import envoy
import gleam/bit_array
import gleam/int
import gleam/io
import gleam/list
import gleam/result
import gleam/string
import simplifile

const secret_key_base = "SCOREBOARD_SECRET_KEY_BASE"

/// Problems that can prevent session key configuration from loading.
pub type SecretKeyError {
  MissingSecret
  InvalidSecretEncoding
  InvalidSecretLength(bytes: Int)
}

/// Load local `.env` files into process env without replacing real env vars.
///
/// Production can ignore this and provide real environment variables. Local
/// development gets the same `envoy` reads after this function runs.
pub fn load_dotenv() -> Nil {
  list.each(["./.env", "../.env"], load_dotenv_file)
}

fn load_dotenv_file(path: String) -> Nil {
  case dotenv_gleam.config_with_preserving_env(path) {
    Ok(Nil) -> Nil
    Error(dotenv_gleam.ErrorReadingEnvFile(simplifile.Enoent)) -> Nil
    Error(error) ->
      io.println_error(
        "Could not load " <> path <> ": " <> string.inspect(error),
      )
  }
}

/// Read the HTTP port from env, defaulting to 8080.
pub fn port() -> Int {
  case envoy.get("PORT") {
    Ok(p) -> int.parse(p) |> result.unwrap(or: 8080)
    Error(Nil) -> 8080
  }
}

/// Read and decode the session secret key.
pub fn secret_key() -> Result(BitArray, SecretKeyError) {
  case envoy.get(secret_key_base) {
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

pub fn secret_key_error_message(error: SecretKeyError) -> String {
  case error {
    MissingSecret ->
      secret_key_base <> " is not set (env var, ./.env, or ../.env)"
    InvalidSecretEncoding -> secret_key_base <> " must be valid base64"
    InvalidSecretLength(bytes) ->
      secret_key_base
      <> " must decode to exactly 32 bytes, got "
      <> int.to_string(bytes)
  }
}
