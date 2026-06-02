import generated/proute/admin/page_input
import generated/proute/admin/pages as admin_pages
import generated/sql/server/games_sql
import gleam/list
import gleam/option
import gleam/string
import gleeunit/should
import lustre/element
import server/admin/mount as admin_mount
import server/admin/pages/games as admin_page
import server/broadcast
import server/domain/game as game_domain
import support/test_db

pub fn admin_games_loads_seeded_data_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  // Use the production data helper to load games
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  should.equal(games != [], True)

  // Drive the page update
  let #(model, _) = admin_page.init(db, page_input.empty_query_params())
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
  let #(model, _) = admin_page.init(db, page_input.empty_query_params())

  let #(failed, _) = admin_page.update(db, model, admin_page.GamesFailed)
  case failed {
    admin_page.Failed -> Nil
    _ -> panic as "expected Failed"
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
  should.equal(game_domain.status_period(updated.status), "Final")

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
  should.equal(updated.status, game_domain.Final)

  // Verify in DB
  let assert Ok(rows) = games_sql.get_game(db, 1)
  let assert [row] = rows
  should.equal(row.final, 1)
}

pub fn negative_scores_rejected_as_local_error_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let #(model, _) = admin_page.init(db, page_input.empty_query_params())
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
  let #(model, _) = admin_page.init(db, page_input.empty_query_params())
  let #(failed, _) = admin_page.update(db, model, admin_page.GamesFailed)

  let #(after, _) =
    admin_page.update(
      db,
      failed,
      admin_page.ScoreUpdated(game_domain.AdminGame(
        id: 1,
        home_code: "TOR",
        away_code: "MTL",
        home_score: 5,
        away_score: 2,
        status: game_domain.Live("4th"),
      )),
    )
  case after {
    admin_page.Failed -> Nil
    _ -> panic as "expected Failed to remain"
  }
}

pub fn admin_mount_render_includes_score_desk_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let registry = broadcast.spawn_registry()
  let app = admin_mount.app(db, registry)

  let #(model, _effect) = app.init("/admin/games")
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  let assert Ok(teams) = admin_page.list_teams_data(db)
  let #(loaded, _) =
    app.update(
      model,
      admin_mount.PageMsg(
        admin_pages.AdminGamesMsg(admin_page.GamesLoaded(games:, teams:)),
      ),
    )

  let rendered = element.to_string(app.view(loaded))
  should.equal(string.contains(rendered, "Score desk"), True)
  should.equal(string.contains(rendered, "TOR"), True)
  should.equal(string.contains(rendered, "MTL"), True)
}

//
// Helpers
//

fn find_game(
  games: List(game_domain.AdminGame),
  id: Int,
) -> game_domain.AdminGame {
  case list.find(games, fn(g) { g.id == id }) {
    Ok(game) -> game
    _ -> panic as "game not found"
  }
}
