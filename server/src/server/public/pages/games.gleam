import generated/sql/server/games_sql
import gleam/int
import gleam/io
import gleam/list
import gleam/string
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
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
