//// Public team detail page.
////
//// The file name `teams/slug_.gleam` declares `/teams/:slug`. Generated Proute
//// glue provides the route param record; this page owns loading the team and
//// deciding how broadcasts should patch or reload its model.

import generated/proute/public/page_input
import generated/sql/server/games_sql
import generated/sql/server/teams_sql
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/string
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/broadcast.{type Broadcast, type BroadcastSubscription, GameUpdated}
import server/domain/game as game_domain
import server/page_context.{type PageContext}
import server/ui

pub type Model {
  Loading
  Loaded(team: TeamDetail, games: List(TeamGame))
  NotFound
  Failed
}

pub type TeamDetail {
  TeamDetail(
    code: String,
    name: String,
    slug: String,
    wins: Int,
    losses: Int,
    points_for: Int,
    points_against: Int,
  )
}

pub type LoadError {
  RowNotFound
  DatabaseError
}

pub type TeamGame {
  TeamGame(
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
  LoadedTeam(team: TeamDetail, games: List(TeamGame))
  TeamNotFound
  LoadFailed
}

/// Start the team page during live navigation.
pub fn init(
  page_context page_context: PageContext,
  route_params route_params: page_input.TeamsSlugRouteParams,
  query_params _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  let page_input.TeamsSlugRouteParams(slug:) = route_params
  #(Loading, reload(page_context:, slug:))
}

/// Build the team page synchronously for the first server-rendered document.
pub fn initial_model(
  page_context page_context: PageContext,
  route_params route_params: page_input.TeamsSlugRouteParams,
  query_params _query_params: page_input.QueryParams,
) -> Model {
  let page_input.TeamsSlugRouteParams(slug:) = route_params
  case load_team_data(page_context:, slug:) {
    Ok(#(team, games)) -> Loaded(team:, games:)
    Error(RowNotFound) -> NotFound
    Error(DatabaseError) -> Failed
  }
}

/// Reload team data after navigation or a broadcast-driven refresh.
///
/// The subscription policy can call this when a broadcast means the aggregate
/// team stats may have changed.
pub fn reload(
  page_context page_context: PageContext,
  slug slug: String,
) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_team_data(page_context:, slug:) {
      Ok(#(team, games)) -> dispatch(LoadedTeam(team:, games:))
      Error(RowNotFound) -> dispatch(TeamNotFound)
      Error(DatabaseError) -> dispatch(LoadFailed)
    }
  })
}

/// Load the team and its recent games from the app database.
pub fn load_team_data(
  page_context page_context: PageContext,
  slug slug: String,
) -> Result(#(TeamDetail, List(TeamGame)), LoadError) {
  case teams_sql.get_team_by_slug(page_context, slug) {
    Ok([row, ..]) -> {
      let code = option.unwrap(row.code, "")
      let team =
        TeamDetail(
          code:,
          name: row.name,
          slug: row.slug,
          wins: row.wins,
          losses: row.losses,
          points_for: row.points_for,
          points_against: row.points_against,
        )
      case games_sql.list_public_games(page_context, code) {
        Ok(rows) -> Ok(#(team, list.map(rows, row_to_team_game)))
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
    Loading ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Team detail", ""),
          html.p([attribute.class("muted")], [html.text("Loading team...")]),
        ]),
      ])
    NotFound -> ui.not_found_view()
    Failed ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Team detail", ""),
          html.p([attribute.class("muted")], [html.text("Failed to load team.")]),
        ]),
      ])
    Loaded(team, games) -> render_team(team, games)
  }
}

fn render_team(team: TeamDetail, games: List(TeamGame)) -> Element(Message) {
  html.main([], [
    html.section([attribute.class("panel")], [
      ui.section_head(team.name, ""),
      html.article([attribute.class("card team-record-card")], [
        html.header([attribute.class("team-record-title")], [
          html.strong([], [html.text(team.code)]),
          html.text(" · " <> team.name),
        ]),
        html.dl([attribute.class("team-record-grid")], [
          html.div([], [
            html.dt([], [html.text("W-L")]),
            html.dd([], [
              html.text(
                int.to_string(team.wins) <> "-" <> int.to_string(team.losses),
              ),
            ]),
          ]),
          html.div([], [
            html.dt([], [html.text("PF")]),
            html.dd([], [html.text(int.to_string(team.points_for))]),
          ]),
          html.div([], [
            html.dt([], [html.text("PA")]),
            html.dd([], [html.text(int.to_string(team.points_against))]),
          ]),
        ]),
      ]),
    ]),
    html.section([attribute.class("panel")], [
      ui.section_head("Recent games", ""),
      case games {
        [] -> html.p([attribute.class("muted")], [html.text("No games yet.")])
        _ ->
          html.div(
            [attribute.class("game-grid")],
            list.map(games, render_team_game),
          )
      },
    ]),
  ])
}

fn render_team_game(game: TeamGame) -> Element(Message) {
  html.article([attribute.class("game-card")], [
    html.div([attribute.class("team-row")], [
      html.a([attribute.href("/teams/" <> game.away_slug)], [
        html.strong([], [html.text(game.away_name)]),
      ]),
      html.span([attribute.class("score")], [
        html.text(int.to_string(game.away_score)),
      ]),
    ]),
    html.div([attribute.class("team-row")], [
      html.a([attribute.href("/teams/" <> game.home_slug)], [
        html.strong([], [html.text(game.home_name)]),
      ]),
      html.span([attribute.class("score")], [
        html.text(int.to_string(game.home_score)),
      ]),
    ]),
    html.div([attribute.class("score-line")], [
      ui.status_badge(game.period, game.is_final),
      html.a([attribute.href("/games/" <> int.to_string(game.id))], [
        html.text("Details"),
      ]),
    ]),
  ])
}

pub fn subscriptions(model: Model) -> List(BroadcastSubscription) {
  case model {
    Loaded(team:, ..) -> [broadcast.TeamInvolved(code: team.code)]
    _ -> []
  }
}

pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  case model, message {
    Loaded(team, games), GameUpdated(live) ->
      case live.home.code == team.code || live.away.code == team.code {
        True -> #(
          Loaded(team:, games: replace_team_game(games:, live:)),
          effect.none(),
        )
        False -> #(model, effect.none())
      }
    _, _ -> #(model, effect.none())
  }
}

fn replace_team_game(
  games games: List(TeamGame),
  live live: game_domain.GameSnapshot,
) -> List(TeamGame) {
  list.map(games, fn(g) {
    case g.id == live.id {
      True -> live_to_team_game(live)
      False -> g
    }
  })
}

fn live_to_team_game(live: game_domain.GameSnapshot) -> TeamGame {
  TeamGame(
    id: live.id,
    home_name: live.home.name,
    home_slug: live.home.slug,
    away_name: live.away.name,
    away_slug: live.away.slug,
    home_score: live.home_score,
    away_score: live.away_score,
    period: game_domain.status_period(live.status),
    is_final: game_domain.status_is_final(live.status),
  )
}

fn row_to_team_game(row: games_sql.ListPublicGamesRow) -> TeamGame {
  TeamGame(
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
