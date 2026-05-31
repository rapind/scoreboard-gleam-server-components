import generated/proute/public/routes as public
import gleeunit/should
import server/public/pages/home_ as home_page
import server/public/pages/not_found_ as not_found_page

pub fn marker_page_modules_are_route_sources_test() -> Nil {
  let _home_source = home_page.RouteSource
  let _not_found_source = not_found_page.RouteSource
  Nil
}

pub fn root_parses_as_home_test() -> Nil {
  should.equal(public.parse_path("/"), public.Home)
}

pub fn games_parses_as_games_test() -> Nil {
  should.equal(public.parse_path("/games"), public.Games)
}

pub fn games_id_parses_as_games_id_test() -> Nil {
  should.equal(public.parse_path("/games/42"), public.GamesId(id: "42"))
}

pub fn standings_parses_as_standings_test() -> Nil {
  should.equal(public.parse_path("/standings"), public.Standings)
}

pub fn team_slug_parses_as_team_test() -> Nil {
  should.equal(
    public.parse_path("/teams/toronto-towers"),
    public.TeamsSlug(slug: "toronto-towers"),
  )
}

pub fn team_slug_percent_decoded_test() -> Nil {
  should.equal(
    public.parse_path("/teams/montr%C3%A9al-meteors"),
    public.TeamsSlug(slug: "montréal-meteors"),
  )
}

pub fn sign_in_parses_as_sign_in_test() -> Nil {
  should.equal(public.parse_path("/sign_in"), public.SignIn)
}

pub fn unknown_path_returns_not_found_test() -> Nil {
  should.equal(public.parse_path("/unknown"), public.NotFound)
}

pub fn not_found_path_parses_as_not_found_test() -> Nil {
  should.equal(public.parse_path("/not_found"), public.NotFound)
}

pub fn too_many_segments_returns_not_found_test() -> Nil {
  should.equal(public.parse_path("/games/42/extra"), public.NotFound)
}

pub fn query_string_does_not_break_parsing_test() -> Nil {
  should.equal(public.parse_path("/games/42?x=1"), public.GamesId(id: "42"))
}

pub fn invalid_percent_encoding_returns_not_found_test() -> Nil {
  should.equal(public.parse_path("/teams/bad%ZZslug"), public.NotFound)
}

pub fn encoded_slash_stays_inside_dynamic_parameter_test() -> Nil {
  should.equal(
    public.parse_path("/teams/north%2Fsouth"),
    public.TeamsSlug(slug: "north/south"),
  )
}

pub fn route_to_path_encodes_dynamic_parameters_test() -> Nil {
  should.equal(
    public.route_to_path(public.TeamsSlug(slug: "north/south")),
    "/teams/north%2Fsouth",
  )
}

pub fn route_helpers_build_routes_test() -> Nil {
  should.equal(public.home_route(), public.Home)
  should.equal(public.games_route(), public.Games)
  should.equal(public.games_id_route(id: "42"), public.GamesId(id: "42"))
  should.equal(public.standings_route(), public.Standings)
  should.equal(
    public.teams_slug_route(slug: "toronto"),
    public.TeamsSlug(slug: "toronto"),
  )
  should.equal(public.sign_in_route(), public.SignIn)
  should.equal(public.not_found_route(), public.NotFound)
}

pub fn path_helpers_build_paths_test() -> Nil {
  should.equal(public.home_path(), "/")
  should.equal(public.games_path(), "/games")
  should.equal(public.games_id_path(id: "42"), "/games/42")
  should.equal(public.sign_in_path(), "/sign_in")
  should.equal(public.not_found_path(), "/not_found")
  should.equal(
    public.teams_slug_path(slug: "north/south"),
    "/teams/north%2Fsouth",
  )
}

pub fn route_to_url_appends_path_to_origin_test() -> Nil {
  should.equal(
    public.route_to_url(
      route: public.GamesId(id: "42"),
      origin: "https://scores.test",
    ),
    "https://scores.test/games/42",
  )
}

pub fn route_to_url_trims_one_origin_slash_test() -> Nil {
  should.equal(
    public.route_to_url(route: public.Standings, origin: "https://scores.test/"),
    "https://scores.test/standings",
  )
}

pub fn url_helpers_build_urls_test() -> Nil {
  should.equal(
    public.home_url(origin: "https://scores.test/"),
    "https://scores.test/",
  )
  should.equal(
    public.games_url(origin: "https://scores.test/"),
    "https://scores.test/games",
  )
  should.equal(
    public.games_id_url(id: "42", origin: "https://scores.test/"),
    "https://scores.test/games/42",
  )
  should.equal(
    public.standings_url(origin: "https://scores.test"),
    "https://scores.test/standings",
  )
  should.equal(
    public.teams_slug_url(slug: "north/south", origin: "https://scores.test"),
    "https://scores.test/teams/north%2Fsouth",
  )
  should.equal(
    public.sign_in_url(origin: "https://scores.test/"),
    "https://scores.test/sign_in",
  )
  should.equal(
    public.not_found_url(origin: "https://scores.test/"),
    "https://scores.test/not_found",
  )
}
