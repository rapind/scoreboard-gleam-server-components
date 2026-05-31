//// Generated. Do not edit.
////
//// mount: public
//// pages: src/public/pages
//// route_root: /

import gleam/bool
import gleam/string
import gleam/uri

pub type Route {
  Home
  Games
  GamesId(id: String)
  Standings
  TeamsSlug(slug: String)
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
    [] -> Home
    ["games"] -> Games
    ["games", id] ->
      case percent_decode(id) {
        Ok(id) -> GamesId(id:)
        Error(Nil) -> NotFound
      }
    ["standings"] -> Standings
    ["teams", slug] ->
      case percent_decode(slug) {
        Ok(slug) -> TeamsSlug(slug:)
        Error(Nil) -> NotFound
      }
    ["sign_in"] -> SignIn
    _ -> NotFound
  }
}

pub fn route_to_path(route: Route) -> String {
  case route {
    Home -> "/"
    Games -> "/games"
    GamesId(id:) -> "/games/" <> uri.percent_encode(id)
    Standings -> "/standings"
    TeamsSlug(slug:) -> "/teams/" <> uri.percent_encode(slug)
    SignIn -> "/sign_in"
    NotFound -> "/"
  }
}

pub fn route_to_url(route route: Route, origin origin: String) -> String {
  trim_trailing_slash(origin) <> route_to_path(route)
}

pub fn home_route() -> Route {
  Home
}

pub fn home_path() -> String {
  route_to_path(home_route())
}

pub fn home_url(origin origin: String) -> String {
  route_to_url(route: home_route(), origin:)
}

pub fn games_route() -> Route {
  Games
}

pub fn games_path() -> String {
  route_to_path(games_route())
}

pub fn games_url(origin origin: String) -> String {
  route_to_url(route: games_route(), origin:)
}

pub fn games_id_route(id id: String) -> Route {
  GamesId(id:)
}

pub fn games_id_path(id id: String) -> String {
  route_to_path(games_id_route(id:))
}

pub fn games_id_url(id id: String, origin origin: String) -> String {
  route_to_url(route: games_id_route(id:), origin:)
}

pub fn standings_route() -> Route {
  Standings
}

pub fn standings_path() -> String {
  route_to_path(standings_route())
}

pub fn standings_url(origin origin: String) -> String {
  route_to_url(route: standings_route(), origin:)
}

pub fn teams_slug_route(slug slug: String) -> Route {
  TeamsSlug(slug:)
}

pub fn teams_slug_path(slug slug: String) -> String {
  route_to_path(teams_slug_route(slug:))
}

pub fn teams_slug_url(slug slug: String, origin origin: String) -> String {
  route_to_url(route: teams_slug_route(slug:), origin:)
}

pub fn sign_in_route() -> Route {
  SignIn
}

pub fn sign_in_path() -> String {
  route_to_path(sign_in_route())
}

pub fn sign_in_url(origin origin: String) -> String {
  route_to_url(route: sign_in_route(), origin:)
}

fn percent_decode(value: String) -> Result(String, Nil) {
  case uri.percent_decode(value) {
    Ok(decoded) -> Ok(decoded)
    Error(_) -> Error(Nil)
  }
}

fn trim_trailing_slash(origin: String) -> String {
  use <- bool.guard(
    when: string.ends_with(origin, "/") == False,
    return: origin,
  )
  string.drop_end(origin, 1)
}
