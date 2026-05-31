//// Admin broadcast subscription policy.
////
//// This module is receive-side policy: it chooses which broadcast topics the
//// admin mount listens to and applies incoming broadcasts to the active page.
//// Mutation fanout lives in `server/admin/broadcasts.gleam`.

import generated/proute/admin/pages
import generated/proute/admin/routes
import lustre/effect.{type Effect}
import server/admin/pages/games as games_page
import server/admin/pages/home_ as home_page
import server/broadcast.{type Broadcast, type BroadcastSubscription, AllGames}

/// Choose broadcast subscriptions from the current admin route.
pub fn route_subscriptions(route: routes.Route) -> List(BroadcastSubscription) {
  case route {
    routes.AdminHome | routes.AdminGames -> [AllGames]
    routes.NotFound -> []
  }
}

/// Apply a broadcast to the active admin page.
pub fn handle_broadcast(
  page page: pages.Page,
  broadcast broadcast: Broadcast,
) -> #(pages.Page, Effect(pages.Message)) {
  case page {
    pages.AdminHomePage(page_model) -> {
      let #(new_model, _effect) =
        home_page.handle_broadcast(page_model, broadcast)
      #(pages.AdminHomePage(new_model), effect.none())
    }

    pages.AdminGamesPage(page_model) -> {
      let #(new_model, _effect) =
        games_page.handle_broadcast(page_model, broadcast)
      #(pages.AdminGamesPage(new_model), effect.none())
    }

    _ -> #(page, effect.none())
  }
}
