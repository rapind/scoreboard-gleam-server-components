//// Public games page.
////
//// This is ordinary app code behind generated Proute glue. The generated
//// `pages.gleam` module chooses this page for `Home | Games`, forwards the app
//// `PageContext` and query params, then wraps this page's model and messages in
//// the mount-wide generated union.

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
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, AllGames, GameUpdated,
}
import server/domain/game as game_domain
import server/page_context.{type PageContext}
import server/ui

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

/// Start the page during live navigation.
///
/// Live navigation returns `Loading` immediately and performs database work in a
/// Lustre effect, so the server component can keep its normal update loop.
pub fn init(
  page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  #(Loading, load_games(page_context))
}

/// Build the page model synchronously for the first server-rendered document.
///
/// Server-rendered fallback HTML cannot wait for Lustre effects, so this page
/// exposes the best model it can build before the WebSocket component starts.
pub fn initial_model(
  page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> Model {
  case load_games_data(page_context) {
    Ok(games) -> Loaded(games:)
    Error(Nil) -> Failed
  }
}

pub fn load_games_data(
  page_context: PageContext,
) -> Result(List(GameSummary), Nil) {
  case games_sql.list_public_games(page_context, "") {
    Ok(rows) -> Ok(list.map(rows, row_to_summary))
    Error(e) -> {
      io.println_error("Failed to load games: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

/// Apply messages produced by this page's own effects.
///
/// Broadcast handling is intentionally outside this function. The app-owned
/// subscription policy decides when broadcasts should patch or reload pages.
pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedGames(games) -> #(Loaded(games:), effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

/// Render only the page body.
///
/// The public mount renders the shared shell and maps this page's messages
/// through generated page glue.
pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading ->
      html.p([attribute.class("muted")], [html.text("Loading games...")])
    Failed ->
      html.p([attribute.class("muted")], [html.text("Failed to load games.")])
    Loaded(games) ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("Today", ""),
          case games {
            [] ->
              html.p([attribute.class("muted")], [
                html.text("Waiting for scores..."),
              ])
            _ ->
              html.div(
                [attribute.class("game-grid")],
                list.map(games, render_game),
              )
          },
        ]),
      ])
  }
}

fn render_game(game: GameSummary) -> Element(Message) {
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

pub fn subscriptions(_model: Model) -> List(BroadcastSubscription) {
  [AllGames]
}

pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  case model, message {
    Loaded(games), GameUpdated(game) -> #(
      Loaded(games: replace_game_in_list(games, live_to_summary(game))),
      effect.none(),
    )
    _, _ -> #(model, effect.none())
  }
}

fn live_to_summary(game: game_domain.GameSnapshot) -> GameSummary {
  GameSummary(
    id: game.id,
    home_name: game.home.name,
    home_slug: game.home.slug,
    away_name: game.away.name,
    away_slug: game.away.slug,
    home_score: game.home_score,
    away_score: game.away_score,
    period: game_domain.status_period(game.status),
    is_final: game_domain.status_is_final(game.status),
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

fn load_games(page_context: PageContext) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_games_data(page_context) {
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
