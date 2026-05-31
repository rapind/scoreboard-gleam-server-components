//// Admin broadcast fanout policy.
////
//// This module is push-side policy. The admin page owns the database mutation;
//// this module turns successful mutation messages into broadcasts for public
//// pages and other admin tabs.

import generated/proute/admin/pages
import server/admin/pages/games as games_page
import server/broadcast.{type Registry}

/// Publish game updates after admin mutations.
///
/// The old page model is passed in so we can translate admin game rows into the
/// public `LiveGame` shape with team metadata. That translation is scoreboard
/// policy, so it stays out of generated page glue.
pub fn publish_if_mutation(
  registry registry: Registry,
  page page: pages.Page,
  msg msg: pages.Message,
) -> Nil {
  case page, msg {
    pages.AdminHomePage(old_model), pages.AdminHomeMsg(inner) ->
      publish_games_mutation(registry:, old_model:, inner:)

    pages.AdminGamesPage(old_model), pages.AdminGamesMsg(inner) ->
      publish_games_mutation(registry:, old_model:, inner:)

    _, _ -> Nil
  }
}

fn publish_games_mutation(
  registry registry: Registry,
  old_model old_model: games_page.Model,
  inner inner: games_page.Message,
) -> Nil {
  let teams = case old_model {
    games_page.Loaded(data) -> data.teams
    _ -> []
  }

  case inner {
    games_page.ScoreUpdated(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameUpdated(game: games_page.admin_game_to_live(
          game:,
          teams:,
        )),
      )
    games_page.GameFinalized(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameUpdated(game: games_page.admin_game_to_live(
          game:,
          teams:,
        )),
      )
    _ -> Nil
  }
}
