import gleam/erlang/process
import gleam/list
import gleam/option
import gleam/string
import gleeunit/should
import server/admin/mount as admin_mount
import server/admin/pages/games as admin_page
import server/broadcast
import server/public/mount
import server/public/pages/games
import server/public/pages/games/id_
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_
import support/test_db

fn tor_mtl_game() -> broadcast.LiveGame {
  broadcast.LiveGame(
    id: 42,
    home_code: "TOR",
    home_name: "Toronto Towers",
    home_slug: "toronto-towers",
    away_code: "MTL",
    away_name: "Montreal Meteors",
    away_slug: "montreal-meteors",
    home_score: 4,
    away_score: 2,
    period: "3rd",
    is_final: False,
  )
}

fn finalized_game() -> broadcast.LiveGame {
  broadcast.LiveGame(
    id: 42,
    home_code: "TOR",
    home_name: "Toronto Towers",
    home_slug: "toronto-towers",
    away_code: "MTL",
    away_name: "Montreal Meteors",
    away_slug: "montreal-meteors",
    home_score: 4,
    away_score: 2,
    period: "Final",
    is_final: True,
  )
}

//
// Subscription matching tests
//

pub fn exact_game_matches_matching_id_test() -> Nil {
  should.equal(broadcast.matches(broadcast.ExactGame(42), tor_mtl_game()), True)
}

pub fn exact_game_rejects_different_id_test() -> Nil {
  should.equal(
    broadcast.matches(broadcast.ExactGame(99), tor_mtl_game()),
    False,
  )
}

pub fn team_involved_matches_home_team_test() -> Nil {
  should.equal(
    broadcast.matches(broadcast.TeamInvolved("TOR"), tor_mtl_game()),
    True,
  )
}

pub fn team_involved_matches_away_team_test() -> Nil {
  should.equal(
    broadcast.matches(broadcast.TeamInvolved("MTL"), tor_mtl_game()),
    True,
  )
}

pub fn team_involved_rejects_uninvolved_team_test() -> Nil {
  should.equal(
    broadcast.matches(broadcast.TeamInvolved("VAN"), tor_mtl_game()),
    False,
  )
}

pub fn finalized_games_matches_finalized_test() -> Nil {
  should.equal(
    broadcast.matches(broadcast.FinalizedGames, finalized_game()),
    True,
  )
}

pub fn finalized_games_rejects_non_final_test() -> Nil {
  should.equal(
    broadcast.matches(broadcast.FinalizedGames, tor_mtl_game()),
    False,
  )
}

pub fn all_games_matches_anything_test() -> Nil {
  should.equal(broadcast.matches(broadcast.AllGames, tor_mtl_game()), True)
  should.equal(broadcast.matches(broadcast.AllGames, finalized_game()), True)
}

pub fn matches_any_returns_true_when_any_sub_matches_test() -> Nil {
  let subs = [broadcast.ExactGame(42), broadcast.TeamInvolved("VAN")]
  should.equal(broadcast.matches_any(subs, tor_mtl_game()), True)
}

pub fn matches_any_returns_false_when_none_match_test() -> Nil {
  let subs = [broadcast.ExactGame(99), broadcast.TeamInvolved("VAN")]
  should.equal(broadcast.matches_any(subs, tor_mtl_game()), False)
}

//
// Page handle_broadcast tests
//

pub fn games_list_broadcast_appends_created_games_test() -> Nil {
  let loaded = games.Loaded(games: [])
  let #(model, _) =
    games.handle_broadcast(loaded, broadcast.GameCreated(tor_mtl_game()))
  case model {
    games.Loaded(g) -> should.equal(list.length(g), 1)
    _ -> panic as "expected Loaded"
  }
}

pub fn games_list_broadcast_replaces_updated_games_test() -> Nil {
  let old =
    games.GameSummary(
      id: 42,
      home_name: "Toronto Towers",
      home_slug: "toronto-towers",
      away_name: "Montreal Meteors",
      away_slug: "montreal-meteors",
      home_score: 1,
      away_score: 0,
      period: "1st",
      is_final: False,
    )
  let loaded = games.Loaded(games: [old])
  let #(model, _) =
    games.handle_broadcast(loaded, broadcast.GameUpdated(tor_mtl_game()))
  case model {
    games.Loaded(g) -> {
      should.equal(list.length(g), 1)
      let assert Ok(first) = list.first(g)
      should.equal(first.home_score, 4)
    }
    _ -> panic as "expected Loaded"
  }
}

pub fn game_detail_broadcast_replaces_matching_game_test() -> Nil {
  let detail =
    id_.GameDetail(
      id: 42,
      home_name: "Toronto Towers",
      home_slug: "toronto-towers",
      away_name: "Montreal Meteors",
      away_slug: "montreal-meteors",
      home_score: 1,
      away_score: 0,
      period: "1st",
      is_final: False,
    )
  let loaded = id_.Loaded(game: detail)
  let #(model, _) =
    id_.handle_broadcast(loaded, broadcast.GameUpdated(tor_mtl_game()))
  case model {
    id_.Loaded(game) -> should.equal(game.home_score, 4)
    _ -> panic as "expected Loaded"
  }
}

pub fn game_detail_broadcast_ignores_non_matching_game_test() -> Nil {
  let detail =
    id_.GameDetail(
      id: 99,
      home_name: "Vancouver Voyagers",
      home_slug: "vancouver-voyagers",
      away_name: "NY Comets",
      away_slug: "new-york-comets",
      home_score: 0,
      away_score: 0,
      period: "Scheduled",
      is_final: False,
    )
  let loaded = id_.Loaded(game: detail)
  let #(model, _) =
    id_.handle_broadcast(loaded, broadcast.GameUpdated(tor_mtl_game()))
  case model {
    id_.Loaded(game) -> should.equal(game.home_score, 0)
    _ -> panic as "expected Loaded"
  }
}

pub fn team_page_broadcast_appends_involving_created_test() -> Nil {
  let loaded =
    slug_.Loaded(
      team: slug_.TeamDetail(
        code: "TOR",
        name: "Toronto Towers",
        slug: "toronto-towers",
      ),
      games: [],
    )
  let #(model, _) =
    slug_.handle_broadcast(loaded, broadcast.GameCreated(tor_mtl_game()))
  case model {
    slug_.Loaded(team: _, games:) -> should.equal(list.length(games), 1)
    _ -> panic as "expected Loaded"
  }
}

pub fn team_page_gamecreated_upserts_existing_game_test() -> Nil {
  let existing =
    slug_.TeamGame(
      id: 42,
      opponent_name: "Montreal Meteors",
      opponent_slug: "montreal-meteors",
      score: "1 - 0",
      period: "1st",
    )
  let loaded =
    slug_.Loaded(
      team: slug_.TeamDetail(
        code: "TOR",
        name: "Toronto Towers",
        slug: "toronto-towers",
      ),
      games: [existing],
    )
  // GameCreated with same id → should replace, not duplicate
  let #(model, _) =
    slug_.handle_broadcast(loaded, broadcast.GameCreated(tor_mtl_game()))
  case model {
    slug_.Loaded(team: _, games:) -> {
      should.equal(list.length(games), 1)
      let assert Ok(first) = list.first(games)
      should.equal(string.contains(first.score, "4 - 2"), True)
    }
    _ -> panic as "expected Loaded"
  }
}

pub fn admin_game_created_publishes_through_registry_test() -> Nil {
  let registry = broadcast.spawn_registry()
  let subject = process.new_subject()
  broadcast.subscribe(registry:, subject:, subscriptions: [broadcast.AllGames])
  broadcast.publish(registry:, broadcast: broadcast.GameCreated(tor_mtl_game()))

  case process.receive(from: subject, within: 1000) {
    Ok(broadcast.GameCreated(game)) -> should.equal(game.home_code, "TOR")
    _ -> panic as "expected GameCreated"
  }
}

pub fn admin_game_updated_publishes_through_registry_test() -> Nil {
  let registry = broadcast.spawn_registry()
  let subject = process.new_subject()
  broadcast.subscribe(registry:, subject:, subscriptions: [broadcast.AllGames])
  broadcast.publish(registry:, broadcast: broadcast.GameUpdated(tor_mtl_game()))

  case process.receive(from: subject, within: 1000) {
    Ok(broadcast.GameUpdated(game)) -> should.equal(game.home_score, 4)
    _ -> panic as "expected GameUpdated"
  }
}

pub fn matches_broadcast_finalized_games_rejects_created_test() -> Nil {
  should.equal(
    broadcast.matches_broadcast(
      broadcast.FinalizedGames,
      broadcast.GameCreated(finalized_game()),
    ),
    False,
  )
}

pub fn matches_broadcast_finalized_games_accepts_updated_final_test() -> Nil {
  should.equal(
    broadcast.matches_broadcast(
      broadcast.FinalizedGames,
      broadcast.GameUpdated(finalized_game()),
    ),
    True,
  )
}

pub fn admin_mount_publishes_after_game_created_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let registry = broadcast.spawn_registry()
  let subject = process.new_subject()
  broadcast.subscribe(registry:, subject:, subscriptions: [broadcast.AllGames])
  let app = admin_mount.app(db, registry)

  let #(model, _effect) = app.init("/admin")
  let assert Ok(teams) = admin_page.list_teams_data(db)
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  let #(loaded, _) =
    app.update(
      model,
      admin_mount.AdminGamesMsg(admin_page.GamesLoaded(games:, teams:)),
    )

  let #(_, _) =
    app.update(
      loaded,
      admin_mount.AdminGamesMsg(
        admin_page.GameCreated(admin_page.AdminGame(
          id: 100,
          home_code: "TOR",
          away_code: "VAN",
          home_score: 0,
          away_score: 0,
          period: "Scheduled",
          is_final: False,
        )),
      ),
    )

  case process.receive(from: subject, within: 1000) {
    Ok(broadcast.GameCreated(game)) -> should.equal(game.id, 100)
    _ -> panic as "expected broadcast from admin mount"
  }
}

pub fn admin_mount_publishes_after_score_updated_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let registry = broadcast.spawn_registry()
  let subject = process.new_subject()
  broadcast.subscribe(registry:, subject:, subscriptions: [broadcast.AllGames])
  let app = admin_mount.app(db, registry)

  let #(model, _effect) = app.init("/admin")
  let assert Ok(teams) = admin_page.list_teams_data(db)
  let assert Ok(games) = admin_page.list_admin_games_data(db:)
  let #(loaded, _) =
    app.update(
      model,
      admin_mount.AdminGamesMsg(admin_page.GamesLoaded(games:, teams:)),
    )

  let #(_, _) =
    app.update(
      loaded,
      admin_mount.AdminGamesMsg(
        admin_page.ScoreUpdated(admin_page.AdminGame(
          id: 1,
          home_code: "TOR",
          away_code: "MTL",
          home_score: 5,
          away_score: 2,
          period: "3rd",
          is_final: False,
        )),
      ),
    )

  case process.receive(from: subject, within: 1000) {
    Ok(broadcast.GameUpdated(game)) -> should.equal(game.home_score, 5)
    _ -> panic as "expected broadcast from admin mount"
  }
}

pub fn standings_reload_on_finalized_broadcast_test() -> Nil {
  let assert Ok(db) = test_db.setup()
  let registry = broadcast.spawn_registry()
  let app = mount.app(db, registry)

  let #(model, _) = app.init("/standings")
  let assert Ok(data) = standings_page.load_standings_data(db)
  let #(loaded, _) =
    app.update(
      model,
      mount.StandingsPageMsg(standings_page.LoadedStandings(data)),
    )

  // Receive a finalized GameUpdated broadcast through the mount
  let #(reloaded, _effect) =
    app.update(
      loaded,
      mount.BroadcastReceived(broadcast.GameUpdated(finalized_game())),
    )

  // The standings page should be set to Loading (reload)
  case reloaded.current_page {
    mount.StandingsPage(standings_page.Loading) -> Nil
    _ -> panic as "expected StandingsPage Loading for reload"
  }
}

pub fn invalid_score_produces_local_error_not_published_test() -> Nil {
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
