//// Minimal .env file reader for local development.
//// Supports the common local-dev format:
////   lines trimmed, blank and `#` comment lines ignored,
////   `KEY=value` (first `=` wins), optional single/double
////   quotes around the value.
////
//// Env vars always take precedence over .env files.
//// Callers are responsible for that precedence check.
////
//// This module only reads from disk; it does not interact
//// with the process environment.

import gleam/list
import gleam/string
import simplifile

/// Read `key` from a .env file at `path`.
/// Returns `Error(Nil)` if the file cannot be read or the
/// key is not found.
pub fn get(from path: String, key key: String) -> Result(String, Nil) {
  case simplifile.read(from: path) {
    Ok(content) -> find_key(content, key)
    Error(_) -> Error(Nil)
  }
}

fn find_key(content: String, key: String) -> Result(String, Nil) {
  content
  |> string.split("\n")
  |> list.map(string.trim)
  |> list.filter(fn(line) { line != "" && !string.starts_with(line, "#") })
  |> list.find_map(fn(line) {
    case string.split_once(line, "=") {
      Ok(#(found_key, found_value)) -> {
        let found_key = string.trim(found_key)
        case found_key == key {
          True -> Ok(strip_quotes(string.trim(found_value)))
          False -> Error(Nil)
        }
      }
      _ -> Error(Nil)
    }
  })
}

fn strip_quotes(value: String) -> String {
  let double = string.starts_with(value, "\"") && string.ends_with(value, "\"")
  let single = string.starts_with(value, "'") && string.ends_with(value, "'")
  case double, single {
    True, _ -> string.drop_start(string.drop_end(value, 1), 1)
    _, True -> string.drop_start(string.drop_end(value, 1), 1)
    _, _ -> value
  }
}
