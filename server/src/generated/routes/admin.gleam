//// Generated. Do not edit.
////
//// mount: admin
//// pages: src/admin/pages
//// route_root: /admin

import gleam/bool
import gleam/string
import gleam/uri

pub type Route {
  AdminHome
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
    [] -> AdminHome
    ["games"] -> AdminGames
    _ -> NotFound
  }
}

pub fn route_to_path(route: Route) -> String {
  case route {
    AdminHome -> "/admin"
    AdminGames -> "/admin/games"
    NotFound -> "/admin"
  }
}

pub fn route_to_url(route route: Route, origin origin: String) -> String {
  trim_trailing_slash(origin) <> route_to_path(route)
}

pub fn admin_home_route() -> Route {
  AdminHome
}

pub fn admin_home_path() -> String {
  route_to_path(admin_home_route())
}

pub fn admin_home_url(origin origin: String) -> String {
  route_to_url(route: admin_home_route(), origin:)
}

pub fn admin_games_route() -> Route {
  AdminGames
}

pub fn admin_games_path() -> String {
  route_to_path(admin_games_route())
}

pub fn admin_games_url(origin origin: String) -> String {
  route_to_url(route: admin_games_route(), origin:)
}

fn trim_trailing_slash(origin: String) -> String {
  use <- bool.guard(
    when: string.ends_with(origin, "/") == False,
    return: origin,
  )
  string.drop_end(origin, 1)
}
