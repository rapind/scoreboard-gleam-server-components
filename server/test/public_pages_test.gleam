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

  let #(model, _effect) = games.init(db)
  let assert Ok(data) = games.load_games_data(db)
  let #(loaded, _) = games.update(model, games.LoadedGames(data))
  let rendered = inspect(games.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn game_detail_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let #(model, _effect) = game_detail.init(db:, id: "1")
  let assert Ok(data) = game_detail.load_game_data(db:, id: 1)
  let #(loaded, _) = game_detail.update(model, game_detail.LoadedGame(data))
  let rendered = inspect(game_detail.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn game_detail_not_found_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let #(model, _effect) = game_detail.init(db:, id: "999")
  let result = game_detail.load_game_data(db:, id: 999)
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

  let #(model, _effect) = game_detail.init(db:, id: "abc")
  case model {
    game_detail.NotFound -> Nil
    _ -> panic as "expected NotFound"
  }
  let rendered = inspect(game_detail.view(model))
  should.equal(string.contains(rendered, "Not found"), True)
}

pub fn standings_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let #(model, _effect) = standings_page.init(db)
  let assert Ok(data) = standings_page.load_standings_data(db)
  let #(loaded, _) =
    standings_page.update(model, standings_page.LoadedStandings(data))
  let rendered = inspect(standings_page.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn team_detail_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let #(model, _effect) = team_page.init(db:, slug: "toronto-towers")
  let assert Ok(#(team, games)) =
    team_page.load_team_data(db:, slug: "toronto-towers")
  let #(loaded, _) =
    team_page.update(model, team_page.LoadedTeam(team:, games:))
  let rendered = inspect(team_page.view(loaded))
  should.equal(string.contains(rendered, "Toronto Towers"), True)
}

pub fn missing_team_is_not_found_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let #(model, _effect) = team_page.init(db:, slug: "nonexistent")
  let result = team_page.load_team_data(db:, slug: "nonexistent")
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

  // Start at / and drive through the load cycle.
  let #(model, _init_effect) = app.init("/")
  case model.current_page {
    mount.GamesPage(games.Loading) -> Nil
    _ -> panic as "expected GamesPage Loading at root"
  }

  // Load games data and dispatch the page message.
  let assert Ok(games_data) = games.load_games_data(db)
  let games_msg = mount.GamesPageMsg(games.LoadedGames(games_data))
  let #(loaded_model, _) = app.update(model, games_msg)

  // Path change to /standings.
  let #(path_model, _) =
    app.update(loaded_model, mount.PathChanged("/standings"))
  case path_model.current_page {
    mount.StandingsPage(standings_page.Loading) -> Nil
    _ -> panic as "expected StandingsPage Loading after path change"
  }

  // Load standings data and dispatch the page message.
  let assert Ok(standings_data) = standings_page.load_standings_data(db)
  let standings_msg =
    mount.StandingsPageMsg(standings_page.LoadedStandings(standings_data))
  let #(final_model, _) = app.update(path_model, standings_msg)

  let rendered = case final_model.current_page {
    mount.StandingsPage(loaded) -> inspect(standings_page.view(loaded))
    _ -> panic as "expected loaded StandingsPage"
  }
  should.equal(string.contains(rendered, "Toronto Towers"), True)
  should.equal(string.contains(rendered, "standings-table"), True)
}

fn inspect(element: element.Element(a)) -> String {
  element.to_string(element)
}
