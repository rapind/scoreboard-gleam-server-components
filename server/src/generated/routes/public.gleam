import gleam/result
import gleam/string
import gleam/uri

pub type Route {
  Games
  GamesId(id: String)
  Standings
  Team(slug: String)
  SignIn
  NotFound
}

/// Parse a raw request path or server component path attribute into a typed
/// route. Query strings and fragments are stripped before parsing.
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
  parse(uri.path_segments(without_fragment))
}

fn parse(segments: List(String)) -> Route {
  case segments {
    [] -> Games
    ["games"] -> Games
    ["games", id] -> GamesId(id: percent_decode(id))
    ["standings"] -> Standings
    ["teams", slug] -> Team(slug: percent_decode(slug))
    ["sign_in"] -> SignIn
    _ -> NotFound
  }
}

fn percent_decode(value: String) -> String {
  result.unwrap(uri.percent_decode(value), value)
}
