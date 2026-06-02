//// Admin score desk page.
////
//// This page owns the admin workflow: loading editable game data, validating
//// score submissions, writing mutations, and returning page messages that the
//// app-owned broadcast fanout can publish. Generated Proute glue only routes
//// messages to this page and wraps the returned model/effects.

import generated/proute/admin/page_input
import generated/sql/server/games_sql
import generated/sql/server/teams_sql
import gleam/dynamic/decode
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import server/broadcast.{type Broadcast}
import server/domain/game as game_domain
import server/domain/team as team_domain
import server/page_context.{type PageContext}
import server/ui
import sqlight.{type Connection}

pub type MutationError {
  GameNotFound
  DbError(reason: String)
}

fn mutation_error_to_string(err: MutationError) -> String {
  case err {
    GameNotFound -> "Game not found"
    DbError(reason:) -> "Database error: " <> reason
  }
}

pub type Model {
  Loading
  Loaded(data: LoadedData)
  Failed
}

pub type LoadedData {
  LoadedData(
    games: List(game_domain.AdminGame),
    teams: List(team_domain.TeamInfo),
    error: Option(String),
  )
}

pub type Message {
  GamesLoaded(
    games: List(game_domain.AdminGame),
    teams: List(team_domain.TeamInfo),
  )
  GamesFailed
  ScoreSubmitted(game_id: Int, home_score: Int, away_score: Int, period: String)
  ScoreUpdated(game: game_domain.AdminGame)
  ScoreUpdateFailed(game_id: Int, reason: String)
  FinalSubmitted(game_id: Int)
  GameFinalized(game: game_domain.AdminGame)
  FinalizeFailed(game_id: Int, reason: String)
  DismissError
}

/// Start the score desk during live navigation.
pub fn init(
  page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  #(Loading, load_games_and_teams(page_context))
}

/// Build the score desk synchronously for the first server-rendered document.
pub fn initial_model(
  page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> Model {
  case list_admin_games_data(db: page_context) {
    Ok(games) ->
      case list_teams_data(page_context) {
        Ok(teams) -> Loaded(LoadedData(games:, teams:, error: None))
        Error(Nil) -> Failed
      }
    Error(Nil) -> Failed
  }
}

/// Apply score desk messages.
///
/// This page accepts `page_context` during update because score and final-state
/// messages write to the database. The generated page glue forwards that context
/// without knowing it is a SQLite connection.
pub fn update(
  page_context page_context: PageContext,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    GamesLoaded(games, teams) -> #(
      Loaded(LoadedData(games:, teams:, error: None)),
      effect.none(),
    )

    GamesFailed -> #(Failed, effect.none())

    ScoreSubmitted(game_id, home_score, away_score, period) ->
      case home_score < 0 || away_score < 0 {
        True -> set_error(model, "Scores cannot be negative")
        False -> #(
          model,
          update_score(
            db: page_context,
            game_id:,
            home_score:,
            away_score:,
            period:,
          ),
        )
      }

    ScoreUpdated(game) -> replace_and_clear_edit(model, game)
    ScoreUpdateFailed(_game_id, reason) -> set_error(model, reason)

    FinalSubmitted(game_id) ->
      case model {
        Loaded(_) -> #(model, mark_final(db: page_context, game_id:))
        _ -> #(model, effect.none())
      }

    GameFinalized(game) -> replace_and_clear_edit(model, game)
    FinalizeFailed(_game_id, reason) -> set_error(model, reason)

    DismissError ->
      case model {
        Loaded(data) -> #(
          Loaded(LoadedData(..data, error: None)),
          effect.none(),
        )
        _ -> #(model, effect.none())
      }
  }
}

pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading ->
      html.p([attribute.class("muted")], [html.text("Loading score desk...")])
    Failed ->
      html.p([attribute.class("muted")], [
        html.text("Failed to load score desk."),
      ])
    Loaded(data) ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Score desk", ""),
          case data.games {
            [] ->
              html.p([attribute.class("muted")], [html.text("No games yet.")])
            _ ->
              html.div(
                [attribute.class("game-grid")],
                list.map(data.games, render_game_card),
              )
          },
          case data.error {
            Some(msg) -> html.p([attribute.class("muted")], [html.text(msg)])
            None -> html.text("")
          },
        ]),
      ])
  }
}

fn render_game_card(game: game_domain.AdminGame) -> Element(Message) {
  html.article([attribute.class("game-card")], [
    html.div([attribute.class("admin-score-row")], [
      html.strong([], [html.text(game.away_code)]),
      html.button(
        [
          attribute.class("small score-control"),
          event.on(
            "click",
            decode.success(ScoreSubmitted(
              game_id: game.id,
              home_score: game.home_score,
              away_score: game.away_score - 1,
              period: "4th",
            )),
          ),
        ],
        [html.text("-")],
      ),
      html.button(
        [
          attribute.class("small score-control"),
          event.on(
            "click",
            decode.success(ScoreSubmitted(
              game_id: game.id,
              home_score: game.home_score,
              away_score: game.away_score + 1,
              period: "4th",
            )),
          ),
        ],
        [html.text("+")],
      ),
      html.span([attribute.class("score")], [
        html.text(int.to_string(game.away_score)),
      ]),
    ]),
    html.div([attribute.class("admin-score-row")], [
      html.strong([], [html.text(game.home_code)]),
      html.button(
        [
          attribute.class("small score-control"),
          event.on(
            "click",
            decode.success(ScoreSubmitted(
              game_id: game.id,
              home_score: game.home_score - 1,
              away_score: game.away_score,
              period: "4th",
            )),
          ),
        ],
        [html.text("-")],
      ),
      html.button(
        [
          attribute.class("small score-control"),
          event.on(
            "click",
            decode.success(ScoreSubmitted(
              game_id: game.id,
              home_score: game.home_score + 1,
              away_score: game.away_score,
              period: "4th",
            )),
          ),
        ],
        [html.text("+")],
      ),
      html.span([attribute.class("score")], [
        html.text(int.to_string(game.home_score)),
      ]),
    ]),
    html.div([attribute.class("score-line admin-status-row")], [
      admin_badge(game),
      case game_domain.status_is_final(game.status) {
        True -> html.span([], [])
        False ->
          html.button(
            [
              attribute.class("small secondary"),
              event.on("click", decode.success(FinalSubmitted(game.id))),
            ],
            [html.text("Finalize")],
          )
      },
    ]),
  ])
}

fn admin_badge(game: game_domain.AdminGame) -> Element(Message) {
  case game.status {
    game_domain.Final ->
      html.span([attribute.class("badge final")], [html.text("Final")])
    game_domain.Scheduled ->
      html.span([attribute.class("badge")], [html.text("Scheduled")])
    game_domain.Live(period) ->
      html.span([attribute.class("badge live")], [html.text(period)])
  }
}

//
// Public data helpers (callable from effects and tests)
//

pub fn list_admin_games_data(
  db db: Connection,
) -> Result(List(game_domain.AdminGame), Nil) {
  case games_sql.list_admin_games(db) {
    Ok(rows) ->
      Ok(
        list.map(rows, fn(r) {
          game_domain.AdminGame(
            id: r.id,
            home_code: r.home_code,
            away_code: r.away_code,
            home_score: r.home_score,
            away_score: r.away_score,
            status: game_domain.status_from_database(r.period, r.final),
          )
        }),
      )
    Error(e) -> {
      io.println_error("admin: list admin games failed: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

pub fn list_teams_data(
  db: Connection,
) -> Result(List(team_domain.TeamInfo), Nil) {
  case teams_sql.list_teams(db:) {
    Ok(rows) ->
      Ok(
        list.map(rows, fn(r) {
          team_domain.TeamInfo(
            code: option.unwrap(r.code, ""),
            name: r.name,
            slug: r.slug,
          )
        }),
      )
    Error(e) -> {
      io.println_error("admin: list teams failed: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

pub fn update_score_data(
  db db: Connection,
  game_id game_id: Int,
  home_score home_score: Int,
  away_score away_score: Int,
  period period: String,
) -> Result(game_domain.AdminGame, MutationError) {
  case
    games_sql.update_game_score(db, home_score, away_score, period, game_id)
  {
    Ok([row]) ->
      Ok(game_domain.AdminGame(
        id: row.id,
        home_code: row.home_code,
        away_code: row.away_code,
        home_score: row.home_score,
        away_score: row.away_score,
        status: game_domain.status_from_database(row.period, row.final),
      ))
    Ok([]) -> Error(GameNotFound)
    Ok(_) -> Error(DbError(reason: "Unexpected result"))
    Error(e) -> Error(DbError(reason: string.inspect(e)))
  }
}

pub fn mark_final_data(
  db db: Connection,
  game_id game_id: Int,
) -> Result(game_domain.AdminGame, MutationError) {
  case games_sql.update_game_final(db, game_id) {
    Ok([row]) ->
      Ok(game_domain.AdminGame(
        id: row.id,
        home_code: row.home_code,
        away_code: row.away_code,
        home_score: row.home_score,
        away_score: row.away_score,
        status: game_domain.status_from_database(row.period, row.final),
      ))
    Ok([]) -> Error(GameNotFound)
    Ok(_) -> Error(DbError(reason: "Unexpected result"))
    Error(e) -> Error(DbError(reason: string.inspect(e)))
  }
}

//
// Effects
//

fn load_games_and_teams(db: Connection) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case list_admin_games_data(db:) {
      Ok(games) ->
        case list_teams_data(db) {
          Ok(teams) -> dispatch(GamesLoaded(games:, teams:))
          Error(Nil) -> dispatch(GamesFailed)
        }
      Error(Nil) -> dispatch(GamesFailed)
    }
  })
}

fn update_score(
  db db: Connection,
  game_id game_id: Int,
  home_score home_score: Int,
  away_score away_score: Int,
  period period: String,
) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case update_score_data(db:, game_id:, home_score:, away_score:, period:) {
      Ok(game) -> dispatch(ScoreUpdated(game))
      Error(err) ->
        dispatch(ScoreUpdateFailed(game_id, mutation_error_to_string(err)))
    }
  })
}

fn mark_final(db db: Connection, game_id game_id: Int) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case mark_final_data(db:, game_id:) {
      Ok(game) -> dispatch(GameFinalized(game))
      Error(err) ->
        dispatch(FinalizeFailed(game_id, mutation_error_to_string(err)))
    }
  })
}

//
// Helpers
//

pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  case model, message {
    Loaded(data), broadcast.GameUpdated(live) -> #(
      Loaded(
        LoadedData(
          ..data,
          games: list.map(data.games, fn(g) {
            case g.id == live.id {
              True -> snapshot_to_admin_game(live)
              False -> g
            }
          }),
          error: None,
        ),
      ),
      effect.none(),
    )
    _, _ -> #(model, effect.none())
  }
}

pub fn admin_game_to_snapshot(
  game game: game_domain.AdminGame,
  teams teams: List(team_domain.TeamInfo),
) -> game_domain.GameSnapshot {
  let home_team = case list.find(teams, fn(t) { t.code == game.home_code }) {
    Ok(t) -> t
    _ ->
      team_domain.TeamInfo(
        code: game.home_code,
        name: game.home_code,
        slug: string.lowercase(game.home_code),
      )
  }
  let away_team = case list.find(teams, fn(t) { t.code == game.away_code }) {
    Ok(t) -> t
    _ ->
      team_domain.TeamInfo(
        code: game.away_code,
        name: game.away_code,
        slug: string.lowercase(game.away_code),
      )
  }
  game_domain.GameSnapshot(
    id: game.id,
    home: game_domain.Team(game.home_code, home_team.name, home_team.slug),
    away: game_domain.Team(game.away_code, away_team.name, away_team.slug),
    home_score: game.home_score,
    away_score: game.away_score,
    status: game.status,
  )
}

fn snapshot_to_admin_game(
  live: game_domain.GameSnapshot,
) -> game_domain.AdminGame {
  game_domain.AdminGame(
    id: live.id,
    home_code: live.home.code,
    away_code: live.away.code,
    home_score: live.home_score,
    away_score: live.away_score,
    status: live.status,
  )
}

fn set_error(model: Model, reason: String) -> #(Model, Effect(Message)) {
  case model {
    Loaded(data) -> #(
      Loaded(LoadedData(..data, error: Some(reason))),
      effect.none(),
    )
    _ -> #(model, effect.none())
  }
}

fn replace_and_clear_edit(
  model: Model,
  game: game_domain.AdminGame,
) -> #(Model, Effect(Message)) {
  case model {
    Loaded(data) -> #(
      Loaded(
        LoadedData(
          ..data,
          games: list.map(data.games, fn(g) {
            case g.id == game.id {
              True -> game
              False -> g
            }
          }),
          error: None,
        ),
      ),
      effect.none(),
    )
    _ -> #(model, effect.none())
  }
}
