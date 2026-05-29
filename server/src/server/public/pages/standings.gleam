import generated/sql/server/standings_sql
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/string
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/broadcast.{type BroadcastSubscription, FinalizedGames}
import sqlight.{type Connection}

pub type Model {
  Loading
  Loaded(rows: List(StandingRow))
  Failed
}

pub type StandingRow {
  StandingRow(
    team_code: String,
    team_name: String,
    team_slug: String,
    wins: Int,
    losses: Int,
    points_for: Int,
    points_against: Int,
  )
}

pub type Message {
  LoadedStandings(rows: List(StandingRow))
  LoadFailed
}

pub fn init(db: Connection) -> #(Model, Effect(Message)) {
  #(Loading, load_standings(db))
}

pub fn load_standings_data(db: Connection) -> Result(List(StandingRow), Nil) {
  case standings_sql.list_standings(db) {
    Ok(rows) -> Ok(list.map(rows, row_to_standing))
    Error(e) -> {
      io.println_error("Failed to load standings: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedStandings(rows) -> #(Loaded(rows:), effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading -> html.div([], [html.text("Loading standings...")])
    Failed -> html.div([], [html.text("Failed to load standings.")])
    Loaded(rows) -> render_standings(rows)
  }
}

fn render_standings(rows: List(StandingRow)) -> Element(Message) {
  html.div([], [
    html.h1([], [html.text("Standings")]),
    html.div([], list.map(rows, render_row)),
  ])
}

fn render_row(row: StandingRow) -> Element(Message) {
  html.div([], [
    html.text(
      row.team_name
      <> " W:"
      <> int.to_string(row.wins)
      <> " L:"
      <> int.to_string(row.losses),
    ),
  ])
}

pub fn subscriptions(_model: Model) -> List(BroadcastSubscription) {
  [FinalizedGames]
}

pub fn reload(db: Connection) -> Effect(Message) {
  effect.map(load_standings(db), fn(msg) { msg })
}

fn load_standings(db: Connection) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_standings_data(db) {
      Ok(rows) -> dispatch(LoadedStandings(rows))
      Error(Nil) -> dispatch(LoadFailed)
    }
  })
}

fn row_to_standing(row: standings_sql.ListStandingsRow) -> StandingRow {
  StandingRow(
    team_code: option.unwrap(row.team_code, ""),
    team_name: row.team_name,
    team_slug: row.slug,
    wins: row.wins,
    losses: row.losses,
    points_for: row.points_for,
    points_against: row.points_against,
  )
}
