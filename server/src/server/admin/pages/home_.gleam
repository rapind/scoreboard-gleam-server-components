//// Admin homepage page.
////
//// `/admin` and `/admin/games` share the same score desk workflow in this
//// example app. The sharing lives here, in app-owned page code, so generated
//// page glue can keep a simple rule: each route source is a page module.

import generated/proute/admin/page_input
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import server/admin/pages/games as games_page
import server/broadcast.{type Broadcast}
import server/page_context.{type PageContext}

pub type Model =
  games_page.Model

pub type Message =
  games_page.Message

/// Start the admin homepage during live navigation.
pub fn init(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  games_page.init(page_context, query_params)
}

/// Build the admin homepage model for the first server-rendered document.
pub fn initial_model(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
) -> Model {
  games_page.initial_model(page_context, query_params)
}

/// Apply score desk messages from the admin homepage.
pub fn update(
  page_context page_context: PageContext,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  games_page.update(page_context, model, msg)
}

/// Render the admin homepage body.
pub fn view(model model: Model) -> Element(Message) {
  games_page.view(model)
}

/// Apply game broadcasts to the homepage the same way the score desk does.
pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  games_page.handle_broadcast(model, message)
}
