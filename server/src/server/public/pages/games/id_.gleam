//// Public game detail page.
////
//// The file name `games/id_.gleam` declares the `/games/:id` route. Generated
//// Proute glue turns that dynamic path segment into `GamesIdRouteParams`, then
//// this page decides how to parse and validate the id for scoreboard data.

import generated/proute/public/page_input
import generated/sql/server/games_sql
import gleam/int
import gleam/io
import gleam/list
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
    scoring_summary: List(String),
  )
}

pub type Message {
  LoadedGame(game: GameDetail)
  GameNotFound
  LoadFailed
}

/// Start the detail page during live navigation.
///
/// Route params stay as strings in generated code. Parsing them here keeps
/// app-specific validation inside the page that understands the data.
pub fn init(
  page_context page_context: PageContext,
  route_params route_params: page_input.GamesIdRouteParams,
  query_params _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  let page_input.GamesIdRouteParams(id:) = route_params
  case int.parse(id) {
    Ok(n) -> #(Loading, load_game(page_context, n))
    Error(Nil) -> #(NotFound, effect.none())
  }
}

/// Build the detail page synchronously for the first server-rendered document.
pub fn initial_model(
  page_context page_context: PageContext,
  route_params route_params: page_input.GamesIdRouteParams,
  query_params _query_params: page_input.QueryParams,
) -> Model {
  let page_input.GamesIdRouteParams(id:) = route_params
  case int.parse(id) {
    Ok(n) ->
      case load_game_data(page_context:, id: n) {
        Ok(game) -> Loaded(game:)
        Error(RowNotFound) -> NotFound
        Error(DatabaseError) -> Failed
      }
    Error(Nil) -> NotFound
  }
}

/// Load the domain data for a parsed game id.
///
/// The page exposes this helper for tests, but generated Proute glue only calls
/// the conventional page functions above.
pub fn load_game_data(
  page_context page_context: PageContext,
  id id: Int,
) -> Result(GameDetail, LoadError) {
  case games_sql.get_game(page_context, id) {
    Ok([row, ..]) -> Ok(row_to_detail(row))
    Ok([]) -> Error(RowNotFound)
    Error(e) -> {
      io.println_error("Failed to load game: " <> string.inspect(e))
      Error(DatabaseError)
    }
  }
}

/// Apply messages produced by the detail page's own load effect.
pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedGame(game) -> #(Loaded(game:), effect.none())
    GameNotFound -> #(NotFound, effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

/// Render the game detail state.
pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Game detail", ""),
          html.p([attribute.class("muted")], [html.text("Loading game...")]),
        ]),
      ])
    NotFound -> ui.not_found_view()
    Failed ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Game detail", ""),
          html.p([attribute.class("muted")], [html.text("Failed to load game.")]),
        ]),
      ])
    Loaded(game) ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Game detail", ""),
          html.div([], [
            html.div([attribute.class("game-card")], [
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
              ui.status_badge(game.period, game.is_final),
            ]),
            html.h2([], [html.text("Scoring summary")]),
            html.ul(
              [],
              list.map(game.scoring_summary, fn(item) {
                html.li([], [html.text(item)])
              }),
            ),
          ]),
        ]),
      ])
  }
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
        True -> #(
          Loaded(game: live_to_detail(live, game.scoring_summary)),
          effect.none(),
        )
        False -> #(model, effect.none())
      }
    _, _ -> #(model, effect.none())
  }
}

fn live_to_detail(
  game: game_domain.GameSnapshot,
  existing_summary: List(String),
) -> GameDetail {
  GameDetail(
    id: game.id,
    home_name: game.home.name,
    home_slug: game.home.slug,
    away_name: game.away.name,
    away_slug: game.away.slug,
    home_score: game.home_score,
    away_score: game.away_score,
    period: game_domain.status_period(game.status),
    is_final: game_domain.status_is_final(game.status),
    scoring_summary: existing_summary,
  )
}

fn load_game(page_context: PageContext, id: Int) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_game_data(page_context:, id:) {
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
    scoring_summary: [],
  )
}
