//// Public broadcast subscription policy.
////
//// This module is intentionally app-owned, not generated page dispatch. It
//// knows how scoreboard routes and page models map to broadcast topics, and it
//// knows how each public page should react when a subscribed broadcast arrives.

import generated/proute/public/pages
import generated/proute/public/routes
import gleam/int
import lustre/effect.{type Effect}
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, AllGames, ExactGame, TeamSlug,
}
import server/public/pages/games as games_page
import server/public/pages/games/id_ as game_detail_page
import server/public/pages/home_ as home_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
import sqlight.{type Connection}

/// Choose broadcast subscriptions from route facts before the page model finishes
/// loading.
///
/// The route module knows only strings. This app-owned policy decides when a
/// string is a game id and which scoreboard broadcast topic should be used.
pub fn route_subscriptions(route: routes.Route) -> List(BroadcastSubscription) {
  case route {
    routes.Home | routes.Games | routes.Standings -> [AllGames]
    routes.GamesId(id) ->
      case int.parse(id) {
        Ok(game_id) -> [ExactGame(id: game_id)]
        Error(Nil) -> []
      }
    routes.TeamsSlug(slug) -> [TeamSlug(slug: slug)]
    routes.SignIn | routes.NotFound -> []
  }
}

/// Get the broadcast subscriptions for a loaded page model.
///
/// Loaded models can be more precise than raw routes because they may know the
/// canonical team or game identity after database loading.
pub fn subscriptions(page: pages.Page) -> List(BroadcastSubscription) {
  case page {
    pages.HomePage(model) -> home_page.subscriptions(model)
    pages.GamesPage(model) -> games_page.subscriptions(model)
    pages.GamesIdPage(route_params: _, model:) ->
      game_detail_page.subscriptions(model)
    pages.StandingsPage(model) -> standings_page.subscriptions(model)
    pages.TeamsSlugPage(route_params: _, model:) ->
      team_page.subscriptions(model)
    _ -> []
  }
}

/// Apply a broadcast to the active page.
///
/// Some pages patch directly from the event. Aggregate pages reload so their
/// derived state stays consistent with the database.
pub fn handle_broadcast(
  db db: Connection,
  page page: pages.Page,
  broadcast broadcast: Broadcast,
) -> #(pages.Page, Effect(pages.Message)) {
  case page {
    pages.HomePage(page_model) -> {
      let #(new_model, _effect) =
        home_page.handle_broadcast(page_model, broadcast)
      #(pages.HomePage(new_model), effect.none())
    }

    pages.GamesPage(page_model) -> {
      let #(new_model, _effect) =
        games_page.handle_broadcast(page_model, broadcast)
      #(pages.GamesPage(new_model), effect.none())
    }

    pages.GamesIdPage(route_params:, model: page_model) -> {
      let #(new_model, _effect) =
        game_detail_page.handle_broadcast(page_model, broadcast)
      #(pages.GamesIdPage(route_params:, model: new_model), effect.none())
    }

    pages.StandingsPage(_page_model) -> {
      let reload_effect =
        standings_page.reload(db)
        |> effect.map(pages.StandingsMsg)
      #(pages.StandingsPage(standings_page.Loading), reload_effect)
    }

    pages.TeamsSlugPage(route_params:, model: page_model) -> {
      let #(new_model, _effect) =
        team_page.handle_broadcast(page_model, broadcast)
      let reload_effect = case page_model {
        team_page.Loaded(team:, ..) ->
          team_page.reload(page_context: db, slug: team.slug)
          |> effect.map(pages.TeamsSlugMsg)
        _ -> effect.none()
      }
      #(pages.TeamsSlugPage(route_params:, model: new_model), reload_effect)
    }

    _ -> #(page, effect.none())
  }
}
