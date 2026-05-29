import generated/routes/public.{
  Games, GamesId, NotFound, SignIn, Standings, Team,
}
import gleeunit/should

pub fn root_parses_as_games_test() -> Nil {
  should.equal(public.parse_path("/"), Games)
}

pub fn games_parses_as_games_test() -> Nil {
  should.equal(public.parse_path("/games"), Games)
}

pub fn games_id_parses_as_games_id_test() -> Nil {
  should.equal(public.parse_path("/games/42"), GamesId(id: "42"))
}

pub fn standings_parses_as_standings_test() -> Nil {
  should.equal(public.parse_path("/standings"), Standings)
}

pub fn team_slug_parses_as_team_test() -> Nil {
  should.equal(
    public.parse_path("/teams/toronto-towers"),
    Team(slug: "toronto-towers"),
  )
}

pub fn team_slug_percent_decoded_test() -> Nil {
  should.equal(
    public.parse_path("/teams/montr%C3%A9al-meteors"),
    Team(slug: "montréal-meteors"),
  )
}

pub fn sign_in_parses_as_sign_in_test() -> Nil {
  should.equal(public.parse_path("/sign_in"), SignIn)
}

pub fn unknown_path_returns_not_found_test() -> Nil {
  should.equal(public.parse_path("/unknown"), NotFound)
}

pub fn too_many_segments_returns_not_found_test() -> Nil {
  should.equal(public.parse_path("/games/42/extra"), NotFound)
}

pub fn query_string_does_not_break_parsing_test() -> Nil {
  should.equal(public.parse_path("/games/42?x=1"), GamesId(id: "42"))
}
