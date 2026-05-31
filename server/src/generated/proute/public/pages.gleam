//// Generated Lustre page glue. Do not edit.
////
//// mount: public
//// pages: src/server/public/pages
//// route_root: /
////
//// This module is the generated bridge between route values and page modules.
//// It owns the repetitive Lustre wiring: page unions, page messages, loading,
//// update forwarding, rendering dispatch, and broadcast handoff.

import generated/proute/public/routes
import gleam/int
import lustre/effect.{type Effect}
import lustre/element
import server/broadcast.{type Broadcast, type BroadcastSubscription}
import server/public/pages/games as games_page
import server/public/pages/games/id_ as game_detail_page
import server/public/pages/sign_in as sign_in_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
import server/ui
import sqlight.{type Connection}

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
  NotFoundPage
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
}

/// Result of parsing a raw path and loading its page.
///
/// Server-component mounts need these values together when the browser path
/// changes: the parsed route for shell state, the page model for rendering, the
/// page effect for asynchronous loading, and route-level subscriptions for the
/// existing runtime subject.
pub type PathLoad {
  PathLoad(
    route: routes.Route,
    page: Page,
    effect: Effect(Message),
    subscriptions: List(BroadcastSubscription),
  )
}

/// Parse a raw path and load the matching page.
///
/// This generated helper keeps the mount from repeating route-specific wiring
/// during live navigation. The mount still owns the server-component subject
/// because that belongs to the runtime, not to page discovery.
pub fn load_path(db db: Connection, raw_path raw_path: String) -> PathLoad {
  let route = routes.parse_path(raw_path)
  let #(page, effect) = load(db:, route:, raw_path:)
  PathLoad(route:, page:, effect:, subscriptions: route_subscriptions(route))
}

/// Result of parsing a raw path and synchronously loading its page.
///
/// Synchronous loading is useful for the first server-rendered document. It
/// returns the parsed route with the page model so the mount shell and page stay
/// in agreement.
pub type SyncPathLoad {
  SyncPathLoad(route: routes.Route, page: Page)
}

/// Parse a raw path and synchronously load the matching page.
pub fn load_path_sync(
  db db: Connection,
  raw_path raw_path: String,
) -> SyncPathLoad {
  let route = routes.parse_path(raw_path)
  SyncPathLoad(route:, page: load_sync(db:, route:, raw_path:))
}

// Load a page for live navigation after the route has already been parsed.
// Pages that need asynchronous work return an effect already mapped into the
// generated page message type.
fn load(
  db db: Connection,
  route route: routes.Route,
  raw_path raw_path: String,
) -> #(Page, Effect(Message)) {
  case route {
    routes.Home | routes.Games -> {
      let #(page_model, effect) = games_page.init(db)
      #(GamesPage(page_model), effect.map(effect, GamesPageMsg))
    }

    routes.GamesId(id) -> {
      let #(page_model, effect) = game_detail_page.init(db:, id:)
      #(GameDetailPage(page_model), effect.map(effect, GameDetailPageMsg))
    }

    routes.SignIn -> {
      let #(page_model, effect) = sign_in_page.init(db, raw_path)
      #(SignInPage(page_model), effect.map(effect, SignInPageMsg))
    }

    routes.Standings -> {
      let #(page_model, effect) = standings_page.init(db)
      #(StandingsPage(page_model), effect.map(effect, StandingsPageMsg))
    }

    routes.TeamsSlug(slug) -> {
      let #(page_model, effect) = team_page.init(db:, slug:)
      #(TeamPage(page_model), effect.map(effect, TeamPageMsg))
    }

    routes.NotFound -> #(NotFoundPage, effect.none())
  }
}

// Load a page synchronously after the route has already been parsed. SSR cannot
// wait for Lustre effects, so each page contributes the best model it can build
// synchronously.
fn load_sync(
  db db: Connection,
  route route: routes.Route,
  raw_path raw_path: String,
) -> Page {
  case route {
    routes.Home | routes.Games -> GamesPage(games_page.initial_model(db))

    routes.GamesId(id) ->
      GameDetailPage(game_detail_page.initial_model(db:, id:))

    routes.SignIn -> {
      let #(page_model, _effect) = sign_in_page.init(db, raw_path)
      SignInPage(page_model)
    }

    routes.Standings -> StandingsPage(standings_page.initial_model(db))

    routes.TeamsSlug(slug) -> TeamPage(team_page.initial_model(db:, slug:))

    routes.NotFound -> NotFoundPage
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
) -> #(Page, Effect(Message), List(BroadcastSubscription)) {
  case page, message {
    GamesPage(page_model), GamesPageMsg(inner) -> {
      let #(new_model, effect) = games_page.update(page_model, inner)
      let page = GamesPage(new_model)
      #(page, effect.map(effect, GamesPageMsg), subscriptions(page))
    }

    GameDetailPage(page_model), GameDetailPageMsg(inner) -> {
      let #(new_model, effect) = game_detail_page.update(page_model, inner)
      let page = GameDetailPage(new_model)
      #(page, effect.map(effect, GameDetailPageMsg), subscriptions(page))
    }

    SignInPage(page_model), SignInPageMsg(inner) -> {
      let #(new_model, effect) = sign_in_page.update(page_model, inner)
      let page = SignInPage(new_model)
      #(page, effect.map(effect, SignInPageMsg), subscriptions(page))
    }

    StandingsPage(page_model), StandingsPageMsg(inner) -> {
      let #(new_model, effect) = standings_page.update(page_model, inner)
      let page = StandingsPage(new_model)
      #(page, effect.map(effect, StandingsPageMsg), subscriptions(page))
    }

    TeamPage(page_model), TeamPageMsg(inner) -> {
      let #(new_model, effect) = team_page.update(page_model, inner)
      let page = TeamPage(new_model)
      #(page, effect.map(effect, TeamPageMsg), subscriptions(page))
    }

    _, _ -> #(page, effect.none(), subscriptions(page))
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

    NotFoundPage -> ui.not_found_view()
  }
}

/// Get subscriptions from a loaded page model.
///
/// This is more precise than route-level subscriptions once data has loaded,
/// because a page can refine a dynamic route into domain-specific interests.
pub fn subscriptions(page: Page) -> List(BroadcastSubscription) {
  case page {
    GamesPage(model) -> games_page.subscriptions(model)
    GameDetailPage(model) -> game_detail_page.subscriptions(model)
    StandingsPage(model) -> standings_page.subscriptions(model)
    TeamPage(model) -> team_page.subscriptions(model)
    _ -> []
  }
}

/// Choose subscriptions from route facts before a page model is fully loaded.
pub fn route_subscriptions(route: routes.Route) -> List(BroadcastSubscription) {
  case route {
    routes.Home | routes.Games | routes.Standings -> [broadcast.AllGames]
    routes.GamesId(id) ->
      case int.parse(id) {
        Ok(game_id) -> [broadcast.ExactGame(id: game_id)]
        Error(Nil) -> []
      }
    routes.TeamsSlug(slug) -> [broadcast.TeamSlug(slug: slug)]
    routes.SignIn | routes.NotFound -> []
  }
}

/// Apply a broadcast to the active page.
///
/// Pages that can patch themselves from the event do so. Pages with aggregate
/// data return a reload effect so their derived state stays correct.
pub fn handle_broadcast(
  db db: Connection,
  page page: Page,
  broadcast broadcast: Broadcast,
) -> #(Page, Effect(Message)) {
  case page {
    GamesPage(page_model) -> {
      let #(new_model, _effect) =
        games_page.handle_broadcast(page_model, broadcast)
      #(GamesPage(new_model), effect.none())
    }

    GameDetailPage(page_model) -> {
      let #(new_model, _effect) =
        game_detail_page.handle_broadcast(page_model, broadcast)
      #(GameDetailPage(new_model), effect.none())
    }

    StandingsPage(_page_model) -> {
      let reload_effect =
        standings_page.reload(db)
        |> effect.map(fn(msg) { StandingsPageMsg(msg) })
      #(StandingsPage(standings_page.Loading), reload_effect)
    }

    TeamPage(page_model) -> {
      let #(new_model, _effect) =
        team_page.handle_broadcast(page_model, broadcast)
      let reload_effect = case page_model {
        team_page.Loaded(team:, ..) ->
          team_page.reload(db:, slug: team.slug)
          |> effect.map(TeamPageMsg)
        _ -> effect.none()
      }
      #(TeamPage(new_model), reload_effect)
    }

    _ -> #(page, effect.none())
  }
}
