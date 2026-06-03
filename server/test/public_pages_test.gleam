import generated/proute/public/page_input
import generated/proute/public/pages as public_pages
import gleam/list
import gleam/string
import gleeunit/should
import lustre/element
import server/broadcast
import server/public/mount
import server/public/pages/games
import server/public/pages/games/id_ as game_detail
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
import support/test_db

pub fn games_list_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()

  let #(model, _effect) = games.init(db, query_params)
  let assert Ok(data) = games.load_games_data(db)
  let #(loaded, _) = games.update(model, games.LoadedGames(data))
  let rendered = inspect(games.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn game_detail_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()
  let route_params = page_input.GamesIdRouteParams(id: "1")

  let #(model, _effect) =
    game_detail.init(page_context: db, route_params:, query_params:)
  let assert Ok(data) = game_detail.load_game_data(page_context: db, id: 1)
  let #(loaded, _) = game_detail.update(model, game_detail.LoadedGame(data))
  let rendered = inspect(game_detail.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn game_detail_not_found_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()
  let route_params = page_input.GamesIdRouteParams(id: "999")

  let #(model, _effect) =
    game_detail.init(page_context: db, route_params:, query_params:)
  let result = game_detail.load_game_data(page_context: db, id: 999)
  let #(after, _) = case result {
    Error(game_detail.RowNotFound) ->
      game_detail.update(model, game_detail.GameNotFound)
    _ -> panic as "expected RowNotFound for nonexistent game id"
  }
  let rendered = inspect(game_detail.view(after))
  should.equal(string.contains(rendered, "Not found"), True)
}

pub fn invalid_game_id_is_not_found_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()
  let route_params = page_input.GamesIdRouteParams(id: "abc")

  let #(model, _effect) =
    game_detail.init(page_context: db, route_params:, query_params:)
  case model {
    game_detail.NotFound -> Nil
    _ -> panic as "expected NotFound"
  }
  let rendered = inspect(game_detail.view(model))
  should.equal(string.contains(rendered, "Not found"), True)
}

pub fn standings_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()

  let #(model, _effect) = standings_page.init(db, query_params)
  let assert Ok(data) = standings_page.load_standings_data(db)
  let #(loaded, _) =
    standings_page.update(model, standings_page.LoadedStandings(data))
  let rendered = inspect(standings_page.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn standings_points_use_final_games_only_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let assert Ok(data) = standings_page.load_standings_data(db)
  let assert Ok(toronto) = list.find(data, fn(row) { row.team_code == "TOR" })

  should.equal(toronto.wins, 2)
  should.equal(toronto.losses, 0)
  should.equal(toronto.points_for, 11)
  should.equal(toronto.points_against, 7)
}

pub fn team_detail_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()
  let route_params = page_input.TeamsSlugRouteParams(slug: "toronto-towers")

  let #(model, _effect) =
    team_page.init(page_context: db, route_params:, query_params:)
  let assert Ok(#(team, games)) =
    team_page.load_team_data(page_context: db, slug: "toronto-towers")
  let #(loaded, _) =
    team_page.update(model, team_page.LoadedTeam(team:, games:))
  let rendered = inspect(team_page.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn team_detail_points_use_final_games_only_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let assert Ok(#(team, _games)) =
    team_page.load_team_data(page_context: db, slug: "toronto-towers")

  should.equal(team.wins, 2)
  should.equal(team.losses, 0)
  should.equal(team.points_for, 11)
  should.equal(team.points_against, 7)
}

pub fn missing_team_is_not_found_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let query_params = page_input.empty_query_params()
  let route_params = page_input.TeamsSlugRouteParams(slug: "nonexistent")

  let #(model, _effect) =
    team_page.init(page_context: db, route_params:, query_params:)
  let result = team_page.load_team_data(page_context: db, slug: "nonexistent")
  let #(after, _) = case result {
    Error(team_page.RowNotFound) ->
      team_page.update(model, team_page.TeamNotFound)
    _ -> panic as "expected RowNotFound for nonexistent team slug"
  }
  let rendered = inspect(team_page.view(after))
  should.equal(string.contains(rendered, "Not found"), True)
}

pub fn path_change_loads_new_page_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let registry = broadcast.spawn_registry()
  let app = mount.app(db, registry, can_access_admin: False)

  // Start at /games with the same synchronously loaded model used by SSR fallback.
  let #(model, _init_effect) = app.init("/games")
  case model.current_page {
    public_pages.GamesPage(games.Loaded(_)) -> Nil
    _ -> panic as "expected GamesPage Loaded"
  }

  // Path change to /standings.
  let #(path_model, _) = app.update(model, mount.PathChanged("/standings"))
  case path_model.current_page {
    public_pages.StandingsPage(standings_page.Loading) -> Nil
    _ -> panic as "expected StandingsPage Loading after path change"
  }

  // Load standings data and dispatch the page message.
  let assert Ok(standings_data) = standings_page.load_standings_data(db)
  let standings_msg =
    mount.PageMsg(
      public_pages.StandingsMsg(standings_page.LoadedStandings(standings_data)),
    )
  let #(final_model, _) = app.update(path_model, standings_msg)

  let rendered = case final_model.current_page {
    public_pages.StandingsPage(loaded) -> inspect(standings_page.view(loaded))
    _ -> panic as "expected loaded StandingsPage"
  }
  should.equal(string.contains(rendered, "Toronto Towers"), True)
  should.equal(string.contains(rendered, "standings-table"), True)
}

fn inspect(element: element.Element(a)) -> String {
  element.to_string(element)
}
