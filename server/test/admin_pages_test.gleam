import generated/sql/server/games_sql
import gleam/list
import gleam/option
import gleam/string
import gleeunit/should
import lustre/element
import server/admin/mount as admin_mount
import server/admin/pages/games as admin_page
import server/broadcast
import support/test_db

pub fn admin_games_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  // Use the production data helper to load games
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  should.equal(games != [], True)

  // Drive the page update
  let #(model, _) = admin_page.init(db)
  let assert Ok(teams) = admin_page.list_teams_data(db)
  let #(loaded, _) =
    admin_page.update(db, model, admin_page.GamesLoaded(games:, teams:))

  case loaded {
    admin_page.Loaded(data) -> {
      should.equal(data.games != [], True)
      // Seeded data has game 1: TOR vs MTL, 4-2, 3rd
      let game = find_game(data.games, 1)
      should.equal(game.home_code, "TOR")
      should.equal(game.away_code, "MTL")
    }
    _ -> panic as "expected Loaded"
  }
}

pub fn admin_games_failed_state_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let #(model, _) = admin_page.init(db)

  let #(failed, _) = admin_page.update(db, model, admin_page.GamesFailed)
  case failed {
    admin_page.Failed -> Nil
    _ -> panic as "expected Failed"
  }
}

pub fn create_game_persists_to_db_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  // Use the production mutation helper
  let assert Ok(game) =
    admin_page.create_game_data(db:, home_code: "TOR", away_code: "VAN")

  should.equal(game.home_code, "TOR")
  should.equal(game.away_code, "VAN")
  should.equal(game.is_final, False)

  // Verify in DB
  let assert Ok(rows) = games_sql.get_game(db, game.id)
  let assert [row] = rows
  should.equal(row.home_code, "TOR")
  should.equal(row.away_code, "VAN")
}

pub fn create_game_rejects_same_team_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let result =
    admin_page.create_game_data(db:, home_code: "TOR", away_code: "TOR")
  case result {
    Error(admin_page.SameTeam) -> Nil
    _ -> panic as "expected SameTeam error"
  }
}

pub fn create_game_rejects_empty_code_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let result = admin_page.create_game_data(db:, home_code: "", away_code: "MTL")
  case result {
    Error(admin_page.EmptyTeamCode) -> Nil
    _ -> panic as "expected EmptyTeamCode error"
  }
}

pub fn create_game_with_whitespace_in_codes_normalizes_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let assert Ok(game) =
    admin_page.create_game_data(db:, home_code: " tor ", away_code: " van ")

  should.equal(game.home_code, "TOR")
  should.equal(game.away_code, "VAN")
}

pub fn create_game_same_team_after_normalization_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let result =
    admin_page.create_game_data(db:, home_code: " tor ", away_code: "TOR")

  case result {
    Error(admin_page.SameTeam) -> Nil
    _ -> panic as "expected SameTeam error for normalized same team"
  }
}

pub fn create_game_adds_to_list_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let #(model, _) = admin_page.init(db)
  let assert Ok(teams) = admin_page.list_teams_data(db)
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  let initial_count = list.length(games)
  let #(loaded, _) =
    admin_page.update(db, model, admin_page.GamesLoaded(games:, teams:))

  // Dispatch the create-game success from a real mutation
  let assert Ok(new_game) =
    admin_page.create_game_data(db:, home_code: "TOR", away_code: "VAN")
  let #(after_create, _) =
    admin_page.update(db, loaded, admin_page.GameCreated(new_game))

  case after_create {
    admin_page.Loaded(data) -> {
      should.equal(list.length(data.games), initial_count + 1)
      should.equal(data.error, option.None)
    }
    _ -> panic as "expected Loaded"
  }
}

pub fn create_game_form_error_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let #(model, _) = admin_page.init(db)
  let #(loaded, _) =
    admin_page.update(db, model, admin_page.GamesLoaded([], []))

  // Submit with empty fields — effect fires but model is unchanged
  let #(with_pending_effect, _) =
    admin_page.update(db, loaded, admin_page.CreateSubmitted)

  // Simulate the effect's result: CreateFailed
  let #(with_error, _) =
    admin_page.update(
      db,
      with_pending_effect,
      admin_page.CreateFailed("Both home and away teams are required"),
    )

  case with_error {
    admin_page.Loaded(data) ->
      should.equal(
        data.error,
        option.Some("Both home and away teams are required"),
      )
    _ -> panic as "expected Loaded"
  }
}

pub fn score_update_persists_to_db_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  // Use the production mutation helper
  let assert Ok(updated) =
    admin_page.update_score_data(
      db:,
      game_id: 1,
      home_score: 5,
      away_score: 2,
      period: "Final",
    )

  should.equal(updated.home_score, 5)
  should.equal(updated.away_score, 2)
  should.equal(updated.period, "Final")

  // Verify in DB
  let assert Ok(rows) = games_sql.get_game(db, 1)
  let assert [row] = rows
  should.equal(row.home_score, 5)
  should.equal(row.away_score, 2)
  should.equal(row.period, "Final")
}

pub fn mark_final_persists_to_db_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  // Use the production mutation helper
  let assert Ok(updated) = admin_page.mark_final_data(db:, game_id: 1)
  should.equal(updated.is_final, True)
  should.equal(updated.period, "Final")

  // Verify in DB
  let assert Ok(rows) = games_sql.get_game(db, 1)
  let assert [row] = rows
  should.equal(row.final, 1)
}

pub fn negative_scores_rejected_as_local_error_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let #(model, _) = admin_page.init(db)
  let #(loaded, _) =
    admin_page.update(db, model, admin_page.GamesLoaded([], []))

  let #(after, _) =
    admin_page.update(
      db,
      loaded,
      admin_page.ScoreSubmitted(
        game_id: 1,
        home_score: -1,
        away_score: 5,
        period: "3rd",
      ),
    )

  case after {
    admin_page.Loaded(data) ->
      should.equal(data.error, option.Some("Scores cannot be negative"))
    _ -> panic as "expected Loaded"
  }
}

pub fn update_after_failed_state_is_noop_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let #(model, _) = admin_page.init(db)
  let #(failed, _) = admin_page.update(db, model, admin_page.GamesFailed)

  let #(after, _) = admin_page.update(db, failed, admin_page.CreateSubmitted)
  case after {
    admin_page.Failed -> Nil
    _ -> panic as "expected Failed to remain"
  }
}

pub fn admin_mount_render_includes_score_desk_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let registry = broadcast.spawn_registry()
  let app = admin_mount.app(db, registry)

  let #(model, _effect) = app.init("/admin")
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  let assert Ok(teams) = admin_page.list_teams_data(db)
  let #(loaded, _) =
    app.update(
      model,
      admin_mount.AdminGamesMsg(admin_page.GamesLoaded(games:, teams:)),
    )

  let rendered = element.to_string(app.view(loaded))
  should.equal(string.contains(rendered, "Score Desk"), True)
  should.equal(string.contains(rendered, "TOR"), True)
  should.equal(string.contains(rendered, "MTL"), True)
}

//
// Helpers
//

fn find_game(
  games: List(admin_page.AdminGame),
  id: Int,
) -> admin_page.AdminGame {
  case list.find(games, fn(g) { g.id == id }) {
    Ok(game) -> game
    _ -> panic as "game not found"
  }
}
