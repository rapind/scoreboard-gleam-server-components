//// Public not-found route source.
////
//// Unknown public URLs and the canonical /not_found path render this page.

import generated/proute/public/page_input
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import server/page_context.{type PageContext}
import server/ui

/// The public not-found page has no local state.
pub type Model {
  Model
}

/// The public not-found page has no interactive messages.
pub type Message {
  NoOp
}

/// Initialize the public not-found page.
pub fn init(
  _page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  #(Model, effect.none())
}

/// Build the public not-found page for synchronous server rendering.
pub fn initial_model(
  _page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> Model {
  Model
}

/// Ignore not-found page messages.
pub fn update(
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  let NoOp = msg
  #(model, effect.none())
}

/// Render the app-owned public not-found view.
pub fn view(_model: Model) -> Element(Message) {
  ui.not_found_view()
}
