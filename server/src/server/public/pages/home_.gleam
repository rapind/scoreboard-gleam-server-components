//// Public homepage page.
////
//// The route source is still `home_.gleam`, but this is now a real page
//// module. The app wants `/` and `/games` to show the same workflow, so this
//// module delegates to the games page instead of asking generated code to know
//// about that app-specific alias.

import generated/proute/public/page_input
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import server/broadcast.{type Broadcast, type BroadcastSubscription}
import server/page_context.{type PageContext}
import server/public/pages/games as games_page

pub type Model =
  games_page.Model

pub type Message =
  games_page.Message

/// Start the homepage during live navigation.
pub fn init(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  games_page.init(page_context, query_params)
}

/// Build the homepage model synchronously for the first server-rendered document.
pub fn initial_model(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
) -> Model {
  games_page.initial_model(page_context, query_params)
}

/// Apply homepage messages.
pub fn update(
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  games_page.update(model, msg)
}

/// Render the homepage body.
pub fn view(model: Model) -> Element(Message) {
  games_page.view(model)
}

/// Reuse the games page subscriptions for the homepage route.
pub fn subscriptions(model model: Model) -> List(BroadcastSubscription) {
  games_page.subscriptions(model)
}

/// Apply game broadcasts to the homepage the same way the games page does.
pub fn handle_broadcast(
  model model: Model,
  message message: Broadcast,
) -> #(Model, Effect(Message)) {
  games_page.handle_broadcast(model, message)
}
