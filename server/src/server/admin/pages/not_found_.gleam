//// Admin not-found route source.
////
//// Unknown admin URLs and the canonical /admin/not_found path render this page.

import generated/proute/admin/page_input
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import server/page_context.{type PageContext}
import server/ui

/// The admin not-found page has no local state.
pub type Model {
  Model
}

/// The admin not-found page has no interactive messages.
pub type Message {
  NoOp
}

/// Initialize the admin not-found page.
pub fn init(
  _page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  #(Model, effect.none())
}

/// Build the admin not-found page for synchronous server rendering.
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

/// Render the app-owned admin not-found view.
pub fn view(_model: Model) -> Element(Message) {
  ui.not_found_view()
}
