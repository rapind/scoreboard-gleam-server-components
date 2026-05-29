import generated/sql/server/games_sql
import gleam/int
import gleam/io
import gleam/list
import gleam/string
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type LiveGame, AllGames,
  GameCreated, GameUpdated,
}
import sqlight.{type Connection}

pub type Model {
  Loading
  Loaded(games: List(GameSummary))
  Failed
}

pub type GameSummary {
  GameSummary(
    id: Int,
    home_name: String,
    home_slug: String,
    away_name: String,
    away_slug: String,
    home_score: Int,
    away_score: Int,
    period: String,
    is_final: Bool,
  )
}

pub type Message {
  LoadedGames(games: List(GameSummary))
  LoadFailed
}

pub fn init(db: Connection) -> #(Model, Effect(Message)) {
  #(Loading, load_games(db))
}

pub fn load_games_data(db: Connection) -> Result(List(GameSummary), Nil) {
  case games_sql.list_public_games(db, "") {
    Ok(rows) -> Ok(list.map(rows, row_to_summary))
    Error(e) -> {
      io.println_error("Failed to load games: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedGames(games) -> #(Loaded(games:), effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading -> html.div([], [html.text("Loading games...")])
    Failed -> html.div([], [html.text("Failed to load games.")])
    Loaded(games) -> render_games(games)
  }
}

fn render_games(games: List(GameSummary)) -> Element(Message) {
  html.div([], [
    html.h1([], [html.text("Games")]),
    html.div([], list.map(games, render_game)),
  ])
}

fn render_game(game: GameSummary) -> Element(Message) {
  let score =
    int.to_string(game.home_score) <> " - " <> int.to_string(game.away_score)

  html.div([], [
    html.text(game.home_name <> " vs " <> game.away_name),
    html.text(" " <> score),
    html.text(" " <> game.period),
  ])
}

pub fn subscriptions(_model: Model) -> List(BroadcastSubscription) {
  [AllGames]
}

pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  case model, message {
    Loaded(games), GameCreated(game) -> {
      let summary = live_to_summary(game)
      case list.any(games, fn(g) { g.id == summary.id }) {
        True -> #(
          Loaded(games: replace_game_in_list(games, summary)),
          effect.none(),
        )
        False -> #(Loaded(games: [summary, ..games]), effect.none())
      }
    }
    Loaded(games), GameUpdated(game) -> #(
      Loaded(games: replace_game_in_list(games, live_to_summary(game))),
      effect.none(),
    )
    _, _ -> #(model, effect.none())
  }
}

fn live_to_summary(game: LiveGame) -> GameSummary {
  GameSummary(
    id: game.id,
    home_name: game.home_name,
    home_slug: game.home_slug,
    away_name: game.away_name,
    away_slug: game.away_slug,
    home_score: game.home_score,
    away_score: game.away_score,
    period: game.period,
    is_final: game.is_final,
  )
}

fn replace_game_in_list(
  games: List(GameSummary),
  game: GameSummary,
) -> List(GameSummary) {
  list.map(games, fn(g) {
    case g.id == game.id {
      True -> game
      False -> g
    }
  })
}

fn load_games(db: Connection) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_games_data(db) {
      Ok(games) -> dispatch(LoadedGames(games))
      Error(Nil) -> dispatch(LoadFailed)
    }
  })
}

fn row_to_summary(row: games_sql.ListPublicGamesRow) -> GameSummary {
  GameSummary(
    id: row.id,
    home_name: row.home_name,
    home_slug: row.home_slug,
    away_name: row.away_name,
    away_slug: row.away_slug,
    home_score: row.home_score,
    away_score: row.away_score,
    period: row.period,
    is_final: row.final != 0,
  )
}
