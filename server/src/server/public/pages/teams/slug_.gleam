import generated/sql/server/games_sql
import generated/sql/server/teams_sql
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/string
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import sqlight.{type Connection}

pub type Model {
  Loading
  Loaded(team: TeamDetail, games: List(TeamGame))
  NotFound
  Failed
}

pub type TeamDetail {
  TeamDetail(code: String, name: String, slug: String)
}

pub type LoadError {
  RowNotFound
  DatabaseError
}

pub type TeamGame {
  TeamGame(
    id: Int,
    opponent_name: String,
    opponent_slug: String,
    score: String,
    period: String,
  )
}

pub type Message {
  LoadedTeam(team: TeamDetail, games: List(TeamGame))
  TeamNotFound
  LoadFailed
}

pub fn init(db db: Connection, slug slug: String) -> #(Model, Effect(Message)) {
  #(Loading, load_team(db, slug))
}

pub fn load_team_data(
  db db: Connection,
  slug slug: String,
) -> Result(#(TeamDetail, List(TeamGame)), LoadError) {
  case teams_sql.get_team_by_slug(db, slug) {
    Ok([row, ..]) -> {
      let code = option.unwrap(row.code, "")
      let team = TeamDetail(code:, name: row.name, slug: row.slug)
      case games_sql.list_public_games(db, code) {
        Ok(rows) -> Ok(#(team, list.map(rows, row_to_team_game(code, _))))
        Error(e) -> {
          io.println_error(
            "Failed to load games for team: " <> string.inspect(e),
          )
          Error(DatabaseError)
        }
      }
    }
    Ok([]) -> Error(RowNotFound)
    Error(e) -> {
      io.println_error("Failed to load team: " <> string.inspect(e))
      Error(DatabaseError)
    }
  }
}

pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedTeam(team, games) -> #(Loaded(team:, games:), effect.none())
    TeamNotFound -> #(NotFound, effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading -> html.div([], [html.text("Loading team...")])
    NotFound -> html.div([], [html.text("Team not found.")])
    Failed -> html.div([], [html.text("Failed to load team.")])
    Loaded(team, games) -> render_team(team, games)
  }
}

fn render_team(team: TeamDetail, games: List(TeamGame)) -> Element(Message) {
  html.div([], [
    html.h1([], [html.text(team.name)]),
    html.h2([], [html.text("Recent Games")]),
    html.div([], list.map(games, render_team_game)),
  ])
}

fn render_team_game(game: TeamGame) -> Element(Message) {
  html.div([], [
    html.text(game.opponent_name <> ": " <> game.score <> " " <> game.period),
  ])
}

fn load_team(db: Connection, slug: String) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_team_data(db:, slug:) {
      Ok(#(team, games)) -> dispatch(LoadedTeam(team:, games:))
      Error(RowNotFound) -> dispatch(TeamNotFound)
      Error(DatabaseError) -> dispatch(LoadFailed)
    }
  })
}

fn row_to_team_game(
  team_code: String,
  row: games_sql.ListPublicGamesRow,
) -> TeamGame {
  let #(opponent, opponent_slug) = case row.home_code {
    _ if row.home_code == team_code -> #(row.away_name, row.away_slug)
    _ -> #(row.home_name, row.home_slug)
  }
  let score =
    int.to_string(row.home_score) <> " - " <> int.to_string(row.away_score)
  TeamGame(
    id: row.id,
    opponent_name: opponent,
    opponent_slug:,
    score:,
    period: row.period,
  )
}
