import gleam/string
import gleam/uri

pub type Route {
  AdminGames
  NotFound
}

/// Parse a raw request path or server component path attribute into a typed
/// admin route. Query strings and fragments are stripped before parsing.
/// Paths must begin with `/admin`.
///
pub fn parse_path(raw: String) -> Route {
  let without_query = case string.split(raw, "?") {
    [path, ..] -> path
    [] -> raw
  }
  let without_fragment = case string.split(without_query, "#") {
    [path, ..] -> path
    [] -> without_query
  }
  let segments = uri.path_segments(without_fragment)

  case segments {
    ["admin", ..rest] -> parse(rest)
    _ -> NotFound
  }
}

fn parse(segments: List(String)) -> Route {
  case segments {
    [] -> AdminGames
    ["games"] -> AdminGames
    _ -> NotFound
  }
}
