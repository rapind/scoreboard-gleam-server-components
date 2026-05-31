//// Generated Lustre page glue. Do not edit.
////
//// mount: admin
//// pages: src/server/admin/pages
//// route_root: /admin
////
//// This module is the generated bridge between admin route values and admin
//// page modules. It owns the repetitive Lustre wiring: page unions, page
//// messages, loading dispatch, update forwarding, and rendering dispatch.

import generated/proute/admin/page_input
import generated/proute/admin/routes
import lustre/effect.{type Effect}
import lustre/element
import server/admin/pages/games as games_page
import server/admin/pages/not_found_ as not_found_page
import server/page_context.{type PageContext}

/// Page models generated from the admin page tree.
pub type Page {
  AdminGamesPage(model: games_page.Model)
  AdminNotFoundPage(model: not_found_page.Model)
}

/// Page messages generated from the admin page tree.
pub type Message {
  AdminGamesMsg(msg: games_page.Message)
  AdminNotFoundMsg(msg: not_found_page.Message)
}

/// Load the admin page for a route.
///
/// The admin mount supplies the app page context. This generated function
/// forwards that page context into the matching page module's conventional
/// `init` function.
pub fn load(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
  route route: routes.Route,
) -> #(Page, Effect(Message)) {
  case route {
    routes.AdminHome | routes.AdminGames -> {
      let #(page_model, effect) = games_page.init(page_context, query_params)
      #(AdminGamesPage(page_model), effect.map(effect, AdminGamesMsg))
    }

    routes.NotFound -> {
      let #(page_model, effect) =
        not_found_page.init(page_context, query_params)
      #(AdminNotFoundPage(page_model), effect.map(effect, AdminNotFoundMsg))
    }
  }
}

/// Build the admin page model for synchronous server rendering.
pub fn load_sync(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
  route route: routes.Route,
) -> Page {
  case route {
    routes.AdminHome | routes.AdminGames ->
      AdminGamesPage(games_page.initial_model(page_context, query_params))

    routes.NotFound ->
      AdminNotFoundPage(not_found_page.initial_model(page_context, query_params))
  }
}

/// Forward an admin page message to the active page.
///
/// Some admin updates need the page context because they mutate server-side
/// state. The generated function passes that page context through without
/// knowing what it contains.
pub fn update(
  page_context page_context: PageContext,
  page page: Page,
  message message: Message,
) -> #(Page, Effect(Message)) {
  case page, message {
    AdminGamesPage(page_model), AdminGamesMsg(inner) -> {
      let #(new_model, page_effect) =
        games_page.update(page_context, page_model, inner)
      #(AdminGamesPage(new_model), effect.map(page_effect, AdminGamesMsg))
    }

    AdminNotFoundPage(page_model), AdminNotFoundMsg(inner) -> {
      let #(new_model, page_effect) = not_found_page.update(page_model, inner)
      #(AdminNotFoundPage(new_model), effect.map(page_effect, AdminNotFoundMsg))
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

    AdminNotFoundPage(page_model) ->
      not_found_page.view(page_model)
      |> element.map(AdminNotFoundMsg)
  }
}
