//// Generated Lustre page glue. Do not edit.
////
//// mount: public
//// pages: src/server/public/pages
//// route_root: /
////
//// This module is the generated bridge between route values and page modules.
//// It owns the repetitive Lustre wiring: page unions, page messages, loading
//// dispatch, update forwarding, and rendering dispatch.

import generated/proute/public/page_input
import generated/proute/public/routes
import lustre/effect.{type Effect}
import lustre/element
import server/page_context.{type PageContext}
import server/public/pages/games as games_page
import server/public/pages/games/id_ as game_detail_page
import server/public/pages/not_found_ as not_found_page
import server/public/pages/sign_in as sign_in_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page

/// Page models generated from the public page tree.
///
/// Each constructor stores the model owned by the matching page module. The
/// mount can keep one `Page` value without knowing the concrete model type for
/// every page.
pub type Page {
  GamesPage(model: games_page.Model)
  GameDetailPage(model: game_detail_page.Model)
  SignInPage(model: sign_in_page.Model)
  StandingsPage(model: standings_page.Model)
  TeamPage(model: team_page.Model)
  NotFoundPage(model: not_found_page.Model)
}

/// Page messages generated from the public page tree.
///
/// The mount receives one generated `Message` type and this module forwards the
/// inner message to the page that owns it.
pub type Message {
  GamesPageMsg(msg: games_page.Message)
  GameDetailPageMsg(msg: game_detail_page.Message)
  SignInPageMsg(msg: sign_in_page.Message)
  StandingsPageMsg(msg: standings_page.Message)
  TeamPageMsg(msg: team_page.Message)
  NotFoundPageMsg(msg: not_found_page.Message)
}

/// Load the page for a route.
///
/// The mount supplies page context and structured query params. This generated
/// function forwards those inputs with any route params into the matching page
/// module's conventional `init` function, then wraps the returned model and
/// effect.
pub fn load(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
  route route: routes.Route,
) -> #(Page, Effect(Message)) {
  case route {
    routes.Home | routes.Games -> {
      let #(page_model, effect) = games_page.init(page_context, query_params)
      #(GamesPage(page_model), effect.map(effect, GamesPageMsg))
    }

    routes.GamesId(id) -> {
      let route_params = page_input.GamesIdRouteParams(id:)
      let #(page_model, effect) =
        game_detail_page.init(page_context:, route_params:, query_params:)
      #(GameDetailPage(page_model), effect.map(effect, GameDetailPageMsg))
    }

    routes.SignIn -> {
      let #(page_model, effect) =
        sign_in_page.init(page_context:, query_params:)
      #(SignInPage(page_model), effect.map(effect, SignInPageMsg))
    }

    routes.Standings -> {
      let #(page_model, effect) =
        standings_page.init(page_context, query_params)
      #(StandingsPage(page_model), effect.map(effect, StandingsPageMsg))
    }

    routes.TeamsSlug(slug) -> {
      let route_params = page_input.TeamsSlugRouteParams(slug:)
      let #(page_model, effect) =
        team_page.init(page_context:, route_params:, query_params:)
      #(TeamPage(page_model), effect.map(effect, TeamPageMsg))
    }

    routes.NotFound -> {
      let #(page_model, effect) =
        not_found_page.init(page_context, query_params)
      #(NotFoundPage(page_model), effect.map(effect, NotFoundPageMsg))
    }
  }
}

/// Build the first page model for server rendering.
///
/// Server-rendered fallback documents cannot wait for Lustre effects, so pages
/// expose synchronous initial models. The generated dispatcher still chooses the
/// page from the route; each page decides what model is safe to render before
/// asynchronous effects have run.
pub fn load_sync(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
  route route: routes.Route,
) -> Page {
  case route {
    routes.Home | routes.Games ->
      GamesPage(games_page.initial_model(page_context, query_params))

    routes.GamesId(id) -> {
      let route_params = page_input.GamesIdRouteParams(id:)
      GameDetailPage(game_detail_page.initial_model(
        page_context:,
        route_params:,
        query_params:,
      ))
    }

    routes.SignIn ->
      SignInPage(sign_in_page.initial_model(page_context:, query_params:))

    routes.Standings ->
      StandingsPage(standings_page.initial_model(page_context, query_params))

    routes.TeamsSlug(slug) -> {
      let route_params = page_input.TeamsSlugRouteParams(slug:)
      TeamPage(team_page.initial_model(
        page_context:,
        route_params:,
        query_params:,
      ))
    }

    routes.NotFound ->
      NotFoundPage(not_found_page.initial_model(page_context, query_params))
  }
}

/// Forward a page message to the page that owns it.
///
/// Messages that arrive for an inactive page are ignored. This is the same guard
/// a hand-written mount would need, but generated here so user code does not
/// repeat it for every page.
pub fn update(
  page page: Page,
  message message: Message,
) -> #(Page, Effect(Message)) {
  case page, message {
    GamesPage(page_model), GamesPageMsg(inner) -> {
      let #(new_model, effect) = games_page.update(page_model, inner)
      let page = GamesPage(new_model)
      #(page, effect.map(effect, GamesPageMsg))
    }

    GameDetailPage(page_model), GameDetailPageMsg(inner) -> {
      let #(new_model, effect) = game_detail_page.update(page_model, inner)
      let page = GameDetailPage(new_model)
      #(page, effect.map(effect, GameDetailPageMsg))
    }

    SignInPage(page_model), SignInPageMsg(inner) -> {
      let #(new_model, effect) = sign_in_page.update(page_model, inner)
      let page = SignInPage(new_model)
      #(page, effect.map(effect, SignInPageMsg))
    }

    StandingsPage(page_model), StandingsPageMsg(inner) -> {
      let #(new_model, effect) = standings_page.update(page_model, inner)
      let page = StandingsPage(new_model)
      #(page, effect.map(effect, StandingsPageMsg))
    }

    TeamPage(page_model), TeamPageMsg(inner) -> {
      let #(new_model, effect) = team_page.update(page_model, inner)
      let page = TeamPage(new_model)
      #(page, effect.map(effect, TeamPageMsg))
    }

    NotFoundPage(page_model), NotFoundPageMsg(inner) -> {
      let #(new_model, effect) = not_found_page.update(page_model, inner)
      let page = NotFoundPage(new_model)
      #(page, effect.map(effect, NotFoundPageMsg))
    }

    _, _ -> #(page, effect.none())
  }
}

/// Render the active page.
///
/// The mount renders the shell. This generated function renders the selected
/// page and maps its messages back into the generated page message type.
pub fn view(page: Page) -> element.Element(Message) {
  case page {
    GamesPage(page_model) ->
      games_page.view(page_model)
      |> element.map(GamesPageMsg)

    GameDetailPage(page_model) ->
      game_detail_page.view(page_model)
      |> element.map(GameDetailPageMsg)

    SignInPage(page_model) ->
      sign_in_page.view(page_model)
      |> element.map(SignInPageMsg)

    StandingsPage(page_model) ->
      standings_page.view(page_model)
      |> element.map(StandingsPageMsg)

    TeamPage(page_model) ->
      team_page.view(page_model)
      |> element.map(TeamPageMsg)

    NotFoundPage(page_model) ->
      not_found_page.view(page_model)
      |> element.map(NotFoundPageMsg)
  }
}
