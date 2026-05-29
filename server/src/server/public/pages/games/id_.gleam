import generated/sql/server/games_sql
import gleam/int
import gleam/io
import gleam/string
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type LiveGame, GameUpdated,
}
import sqlight.{type Connection}

pub type Model {
  Loading
  Loaded(game: GameDetail)
  NotFound
  Failed
}

pub type LoadError {
  RowNotFound
  DatabaseError
}

pub type GameDetail {
  GameDetail(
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
  LoadedGame(game: GameDetail)
  GameNotFound
  LoadFailed
}

pub fn init(db db: Connection, id id: String) -> #(Model, Effect(Message)) {
  case int.parse(id) {
    Ok(n) -> #(Loading, load_game(db, n))
    Error(Nil) -> #(NotFound, effect.none())
  }
}

pub fn load_game_data(
  db db: Connection,
  id id: Int,
) -> Result(GameDetail, LoadError) {
  case games_sql.get_game(db, id) {
    Ok([row, ..]) -> Ok(row_to_detail(row))
    Ok([]) -> Error(RowNotFound)
    Error(e) -> {
      io.println_error("Failed to load game: " <> string.inspect(e))
      Error(DatabaseError)
    }
  }
}

pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedGame(game) -> #(Loaded(game:), effect.none())
    GameNotFound -> #(NotFound, effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading -> html.div([], [html.text("Loading game...")])
    NotFound -> html.div([], [html.text("Game not found.")])
    Failed -> html.div([], [html.text("Failed to load game.")])
    Loaded(game) -> render_game(game)
  }
}

fn render_game(game: GameDetail) -> Element(Message) {
  let score =
    int.to_string(game.home_score) <> " - " <> int.to_string(game.away_score)

  html.div([], [
    html.h1([], [html.text(game.home_name <> " vs " <> game.away_name)]),
    html.text(score),
    html.text(" " <> game.period),
  ])
}

pub fn subscriptions(model: Model) -> List(BroadcastSubscription) {
  case model {
    Loaded(game) -> [broadcast.ExactGame(id: game.id)]
    _ -> []
  }
}

pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  case model, message {
    Loaded(game), GameUpdated(live) ->
      case live.id == game.id {
        True -> #(Loaded(game: live_to_detail(live)), effect.none())
        False -> #(model, effect.none())
      }
    _, _ -> #(model, effect.none())
  }
}

fn live_to_detail(game: LiveGame) -> GameDetail {
  GameDetail(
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

fn load_game(db: Connection, id: Int) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_game_data(db:, id:) {
      Ok(game) -> dispatch(LoadedGame(game))
      Error(RowNotFound) -> dispatch(GameNotFound)
      Error(DatabaseError) -> dispatch(LoadFailed)
    }
  })
}

fn row_to_detail(row: games_sql.GetGameRow) -> GameDetail {
  GameDetail(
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
