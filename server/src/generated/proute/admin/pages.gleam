//// Generated Lustre page glue. Do not edit.
////
//// mount: admin
//// pages: src/server/admin/pages
//// route_root: /admin
////
//// This module is the generated bridge between admin route values and admin
//// page modules. It keeps the hand-written admin mount focused on its shell and
//// server-component runtime wiring.

import generated/proute/admin/routes
import lustre/effect.{type Effect}
import lustre/element
import server/admin/pages/games as games_page
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type Registry,
}
import server/ui
import sqlight.{type Connection}

/// Page models generated from the admin page tree.
pub type Page {
  AdminGamesPage(model: games_page.Model)
  AdminNotFoundPage
}

/// Page messages generated from the admin page tree.
pub type Message {
  AdminGamesMsg(msg: games_page.Message)
}

/// Result of parsing a raw path and loading its admin page.
///
/// Admin loading is synchronous in this app, so the result carries the parsed
/// route, loaded page model, and route-level subscriptions.
pub type PathLoad {
  PathLoad(
    route: routes.Route,
    page: Page,
    subscriptions: List(BroadcastSubscription),
  )
}

/// Parse a raw path and load the matching admin page.
pub fn load_path(db db: Connection, raw_path raw_path: String) -> PathLoad {
  let route = routes.parse_path(raw_path)
  PathLoad(
    route:,
    page: load(db:, route:),
    subscriptions: route_subscriptions(route),
  )
}

// Load the active admin page for a generated route.
fn load(db db: Connection, route route: routes.Route) -> Page {
  case route {
    routes.AdminHome | routes.AdminGames ->
      AdminGamesPage(games_page.initial_model(db))
    routes.NotFound -> AdminNotFoundPage
  }
}

/// Forward a generated admin page message.
///
/// The generated layer owns the repetitive page-message case expression and the
/// score-change broadcast convention used by the admin page.
pub fn update(
  db db: Connection,
  registry registry: Registry,
  page page: Page,
  message message: Message,
) -> #(Page, Effect(Message)) {
  case page, message {
    AdminGamesPage(page_model), AdminGamesMsg(inner) -> {
      let #(new_model, page_effect) = games_page.update(db, page_model, inner)
      publish_if_mutation(registry:, msg: inner, old_model: page_model)
      #(AdminGamesPage(new_model), effect.map(page_effect, AdminGamesMsg))
    }

    _, _ -> #(page, effect.none())
  }
}

/// Render the active admin page.
pub fn view(page: Page) -> element.Element(Message) {
  case page {
    AdminGamesPage(page_model) ->
      games_page.view(page_model)
      |> element.map(AdminGamesMsg)

    AdminNotFoundPage -> ui.not_found_view()
  }
}

// Choose admin subscriptions from the route before page rendering.
fn route_subscriptions(route: routes.Route) -> List(BroadcastSubscription) {
  case route {
    routes.AdminHome | routes.AdminGames -> [broadcast.AllGames]
    routes.NotFound -> []
  }
}

/// Apply a game broadcast to the active admin page.
pub fn handle_broadcast(
  page page: Page,
  broadcast broadcast: Broadcast,
) -> #(Page, Effect(Message)) {
  case page {
    AdminGamesPage(page_model) -> {
      let #(new_model, _effect) =
        games_page.handle_broadcast(page_model, broadcast)
      #(AdminGamesPage(new_model), effect.none())
    }

    AdminNotFoundPage -> #(page, effect.none())
  }
}

// Publish live-game updates after admin mutations. The admin page owns the
// database write; the generated glue owns notifying the running app that the
// game changed.
fn publish_if_mutation(
  registry registry: Registry,
  msg msg: games_page.Message,
  old_model old_model: games_page.Model,
) -> Nil {
  let teams = case old_model {
    games_page.Loaded(data) -> data.teams
    _ -> []
  }
  case msg {
    games_page.ScoreUpdated(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameUpdated(game: games_page.admin_game_to_live(
          game,
          teams,
        )),
      )
    games_page.GameFinalized(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameUpdated(game: games_page.admin_game_to_live(
          game,
          teams,
        )),
      )
    _ -> Nil
  }
}
