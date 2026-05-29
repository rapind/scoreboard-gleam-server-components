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
import lustre/server_component
import server/broadcast.{type Broadcast, type LiveGame, LiveGame}
import sqlight.{type Connection}

pub type MutationError {
  EmptyTeamCode
  SameTeam
  GameNotFound
  DbError(reason: String)
}

fn mutation_error_to_string(err: MutationError) -> String {
  case err {
    EmptyTeamCode -> "Both home and away teams are required"
    SameTeam -> "Home and away teams must differ"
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
    games: List(AdminGame),
    teams: List(TeamInfo),
    create_home: String,
    create_away: String,
    error: Option(String),
  )
}

pub type TeamInfo {
  TeamInfo(code: String, name: String, slug: String)
}

pub type AdminGame {
  AdminGame(
    id: Int,
    home_code: String,
    away_code: String,
    home_score: Int,
    away_score: Int,
    period: String,
    is_final: Bool,
  )
}

pub type Message {
  GamesLoaded(games: List(AdminGame), teams: List(TeamInfo))
  GamesFailed
  CreateHomeChanged(code: String)
  CreateAwayChanged(code: String)
  CreateSubmitted
  GameCreated(game: AdminGame)
  CreateFailed(reason: String)
  ScoreSubmitted(game_id: Int, home_score: Int, away_score: Int, period: String)
  ScoreUpdated(game: AdminGame)
  ScoreUpdateFailed(game_id: Int, reason: String)
  FinalSubmitted(game_id: Int)
  GameFinalized(game: AdminGame)
  FinalizeFailed(game_id: Int, reason: String)
  DismissError
}

pub fn init(db: Connection) -> #(Model, Effect(Message)) {
  #(Loading, load_games_and_teams(db))
}

pub fn update(
  db db: Connection,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    GamesLoaded(games, teams) -> #(
      Loaded(LoadedData(
        games:,
        teams:,
        create_home: "",
        create_away: "",
        error: None,
      )),
      effect.none(),
    )

    GamesFailed -> #(Failed, effect.none())

    CreateHomeChanged(code) ->
      update_create_field(model:, field: "home", value: code)
    CreateAwayChanged(code) ->
      update_create_field(model:, field: "away", value: code)

    CreateSubmitted ->
      case model {
        Loaded(data) -> #(
          model,
          create_game(
            db:,
            home_code: data.create_home,
            away_code: data.create_away,
          ),
        )
        _ -> #(model, effect.none())
      }

    GameCreated(game) ->
      case model {
        Loaded(data) -> #(
          Loaded(
            LoadedData(
              ..data,
              games: [game, ..data.games],
              create_home: "",
              create_away: "",
              error: None,
            ),
          ),
          effect.none(),
        )
        _ -> #(model, effect.none())
      }

    CreateFailed(reason) -> set_error(model, reason)

    ScoreSubmitted(game_id, home_score, away_score, period) ->
      case home_score < 0 || away_score < 0 {
        True -> set_error(model, "Scores cannot be negative")
        False -> #(
          model,
          update_score(db:, game_id:, home_score:, away_score:, period:),
        )
      }

    ScoreUpdated(game) -> replace_and_clear_edit(model, game)
    ScoreUpdateFailed(_game_id, reason) -> set_error(model, reason)

    FinalSubmitted(game_id) ->
      case model {
        Loaded(_) -> #(model, mark_final(db:, game_id:))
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
    Loading -> html.div([], [html.text("Loading score desk...")])
    Failed -> html.div([], [html.text("Failed to load score desk.")])
    Loaded(data) -> render_loaded(data)
  }
}

fn render_loaded(data: LoadedData) -> Element(Message) {
  html.div([], [
    html.h1([], [html.text("Score Desk")]),
    render_error(data.error),
    render_create_form(data),
    render_games_table(data.games),
  ])
}

fn render_error(error: Option(String)) -> Element(Message) {
  case error {
    Some(msg) -> html.div([attribute.style("color", "red")], [html.text(msg)])
    None -> html.text("")
  }
}

fn render_create_form(data: LoadedData) -> Element(Message) {
  html.div([], [
    html.h2([], [html.text("Create Game")]),
    render_team_code_input(
      "Home (e.g. TOR)",
      data.create_home,
      CreateHomeChanged,
    ),
    html.text(" vs "),
    render_team_code_input(
      "Away (e.g. MTL)",
      data.create_away,
      CreateAwayChanged,
    ),
    html.text(" "),
    html.button([event.on("click", decode.success(CreateSubmitted))], [
      html.text("Create"),
    ]),
    html.br([]),
    html.text("Teams: "),
    html.text(string.join(
      list.map(data.teams, fn(t) { t.code <> "=" <> t.name }),
      ", ",
    )),
  ])
}

fn render_team_code_input(
  placeholder: String,
  value: String,
  msg: fn(String) -> Message,
) -> Element(Message) {
  html.input([
    attribute.type_("text"),
    attribute.placeholder(placeholder),
    attribute.value(value),
    attribute.style("width", "120px"),
    server_component.include(
      event.on(
        "change",
        decode.at(["target", "value"], decode.string)
          |> decode.map(msg),
      ),
      ["target.value"],
    ),
  ])
}

fn render_games_table(games: List(AdminGame)) -> Element(Message) {
  html.div([], [
    html.h2([], [html.text("Games")]),
    html.table([], [
      html.thead([], [
        html.tr([], [
          html.th([], [html.text("Home")]),
          html.th([], [html.text("Away")]),
          html.th([], [html.text("Score")]),
          html.th([], [html.text("Period")]),
          html.th([], [html.text("Actions")]),
        ]),
      ]),
      html.tbody([], list.map(games, render_game_row)),
    ]),
  ])
}

fn render_game_row(game: AdminGame) -> Element(Message) {
  html.tr([], [
    html.td([], [html.text(game.home_code)]),
    html.td([], [html.text(game.away_code)]),
    html.td([], [
      html.text(
        int.to_string(game.home_score)
        <> " - "
        <> int.to_string(game.away_score),
      ),
    ]),
    html.td([], [html.text(game.period)]),
    html.td([], [
      case game.is_final {
        True -> html.text("Final")
        False ->
          html.div([], [
            html.button(
              [
                event.on(
                  "click",
                  decode.success(ScoreSubmitted(
                    game_id: game.id,
                    home_score: game.home_score + 1,
                    away_score: game.away_score,
                    period: game.period,
                  )),
                ),
              ],
              [html.text("+1 Home")],
            ),
            html.button(
              [
                event.on(
                  "click",
                  decode.success(ScoreSubmitted(
                    game_id: game.id,
                    home_score: game.home_score,
                    away_score: game.away_score + 1,
                    period: game.period,
                  )),
                ),
              ],
              [html.text("+1 Away")],
            ),
            html.button(
              [event.on("click", decode.success(FinalSubmitted(game.id)))],
              [html.text("Final")],
            ),
          ])
      },
    ]),
  ])
}

//
// Public data helpers (callable from effects and tests)
//

pub fn list_admin_games_data(
  db db: Connection,
) -> Result(List(AdminGame), Nil) {
  case games_sql.list_admin_games(db) {
    Ok(rows) ->
      Ok(
        list.map(rows, fn(r) {
          AdminGame(
            id: r.id,
            home_code: r.home_code,
            away_code: r.away_code,
            home_score: r.home_score,
            away_score: r.away_score,
            period: r.period,
            is_final: r.final != 0,
          )
        }),
      )
    Error(e) -> {
      io.println_error("admin: list admin games failed: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

pub fn list_teams_data(db: Connection) -> Result(List(TeamInfo), Nil) {
  case teams_sql.list_teams(db:) {
    Ok(rows) ->
      Ok(
        list.map(rows, fn(r) {
          TeamInfo(code: option.unwrap(r.code, ""), name: r.name, slug: r.slug)
        }),
      )
    Error(e) -> {
      io.println_error("admin: list teams failed: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

pub fn create_game_data(
  db db: Connection,
  home_code home_code: String,
  away_code away_code: String,
) -> Result(AdminGame, MutationError) {
  let home = string.trim(home_code) |> string.uppercase
  let away = string.trim(away_code) |> string.uppercase
  case home == "" || away == "" {
    True -> Error(EmptyTeamCode)
    _ ->
      case home == away {
        True -> Error(SameTeam)
        _ ->
          case games_sql.create_game(db, home, away) {
            Ok([row]) ->
              Ok(AdminGame(
                id: row.id,
                home_code: row.home_code,
                away_code: row.away_code,
                home_score: row.home_score,
                away_score: row.away_score,
                period: row.period,
                is_final: row.final != 0,
              ))
            Ok(_) -> Error(DbError(reason: "Game was not created"))
            Error(e) -> Error(DbError(reason: string.inspect(e)))
          }
      }
  }
}

pub fn update_score_data(
  db db: Connection,
  game_id game_id: Int,
  home_score home_score: Int,
  away_score away_score: Int,
  period period: String,
) -> Result(AdminGame, MutationError) {
  case
    games_sql.update_game_score(db, home_score, away_score, period, game_id)
  {
    Ok([row]) ->
      Ok(AdminGame(
        id: row.id,
        home_code: row.home_code,
        away_code: row.away_code,
        home_score: row.home_score,
        away_score: row.away_score,
        period: row.period,
        is_final: row.final != 0,
      ))
    Ok([]) -> Error(GameNotFound)
    Ok(_) -> Error(DbError(reason: "Unexpected result"))
    Error(e) -> Error(DbError(reason: string.inspect(e)))
  }
}

pub fn mark_final_data(
  db db: Connection,
  game_id game_id: Int,
) -> Result(AdminGame, MutationError) {
  case games_sql.update_game_final(db, game_id) {
    Ok([row]) ->
      Ok(AdminGame(
        id: row.id,
        home_code: row.home_code,
        away_code: row.away_code,
        home_score: row.home_score,
        away_score: row.away_score,
        period: row.period,
        is_final: row.final != 0,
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

fn create_game(
  db db: Connection,
  home_code home_code: String,
  away_code away_code: String,
) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case create_game_data(db:, home_code:, away_code:) {
      Ok(game) -> dispatch(GameCreated(game))
      Error(err) -> dispatch(CreateFailed(mutation_error_to_string(err)))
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

fn update_create_field(
  model model: Model,
  field field: String,
  value value: String,
) -> #(Model, Effect(Message)) {
  case model {
    Loaded(data) -> {
      let norm = string.trim(value) |> string.uppercase
      case field {
        "home" -> #(
          Loaded(LoadedData(..data, create_home: norm, error: None)),
          effect.none(),
        )
        "away" -> #(
          Loaded(LoadedData(..data, create_away: norm, error: None)),
          effect.none(),
        )
        _ -> #(model, effect.none())
      }
    }
    _ -> #(model, effect.none())
  }
}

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
              True -> live_to_admin_game(live)
              False -> g
            }
          }),
          error: None,
        ),
      ),
      effect.none(),
    )
    Loaded(data), broadcast.GameCreated(live) -> {
      let game = live_to_admin_game(live)
      #(
        Loaded(
          LoadedData(..data, games: upsert_game(data.games, game), error: None),
        ),
        effect.none(),
      )
    }
    _, _ -> #(model, effect.none())
  }
}

fn upsert_game(games: List(AdminGame), game: AdminGame) -> List(AdminGame) {
  case list.any(games, fn(g) { g.id == game.id }) {
    True ->
      list.map(games, fn(g) {
        case g.id == game.id {
          True -> game
          False -> g
        }
      })
    False -> [game, ..games]
  }
}

pub fn admin_game_to_live(
  game game: AdminGame,
  teams teams: List(TeamInfo),
) -> LiveGame {
  let home_team = case list.find(teams, fn(t) { t.code == game.home_code }) {
    Ok(t) -> t
    _ ->
      TeamInfo(
        code: game.home_code,
        name: game.home_code,
        slug: string.lowercase(game.home_code),
      )
  }
  let away_team = case list.find(teams, fn(t) { t.code == game.away_code }) {
    Ok(t) -> t
    _ ->
      TeamInfo(
        code: game.away_code,
        name: game.away_code,
        slug: string.lowercase(game.away_code),
      )
  }
  LiveGame(
    id: game.id,
    home_code: game.home_code,
    home_name: home_team.name,
    home_slug: home_team.slug,
    away_code: game.away_code,
    away_name: away_team.name,
    away_slug: away_team.slug,
    home_score: game.home_score,
    away_score: game.away_score,
    period: game.period,
    is_final: game.is_final,
  )
}

fn live_to_admin_game(live: LiveGame) -> AdminGame {
  AdminGame(
    id: live.id,
    home_code: live.home_code,
    away_code: live.away_code,
    home_score: live.home_score,
    away_score: live.away_score,
    period: live.period,
    is_final: live.is_final,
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
  game: AdminGame,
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
