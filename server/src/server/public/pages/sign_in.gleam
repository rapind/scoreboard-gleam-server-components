//// Public sign-in page.
////
//// This page is useful for showing why generated page glue passes
//// `query_params` as a structured bag. The page reads `return_to` from the URL
//// query string without needing the raw request path.

import generated/proute/public/page_input
import gleam/list
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/page_context.{type PageContext}

pub type Model {
  SignInForm(error: Bool, return_to: String)
}

pub type Message {
  NoOp
}

/// Initialize the sign-in form for live navigation.
pub fn init(
  page_context page_context: PageContext,
  query_params query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  #(initial_model(page_context:, query_params:), effect.none())
}

/// Build the sign-in form for the first server-rendered document.
pub fn initial_model(
  page_context _page_context: PageContext,
  query_params query_params: page_input.QueryParams,
) -> Model {
  let return_to = case first_query_param(query_params:, key: "return_to") {
    Ok(path) -> path
    Error(Nil) -> "/admin/games"
  }
  SignInForm(error: False, return_to:)
}

// Query strings are open-ended and may repeat keys. This page only needs the
// first `return_to` value, so it keeps that policy local instead of asking the
// generated `page_input` module to grow app-specific helpers.
fn first_query_param(
  query_params query_params: page_input.QueryParams,
  key key: String,
) -> Result(String, Nil) {
  let page_input.QueryParams(values) = query_params
  list.find_map(values, fn(pair) {
    case pair.0 == key {
      True -> Ok(pair.1)
      False -> Error(Nil)
    }
  })
}

/// Sign-in uses an ordinary HTTP POST, so the page has no Lustre interactions.
pub fn update(
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  let NoOp = msg
  #(model, effect.none())
}

/// Render the sign-in form.
pub fn view(model: Model) -> Element(Message) {
  let error_message = case model.error {
    True ->
      html.p([attribute.class("muted")], [html.text("Invalid sign-in code.")])
    False -> html.text("")
  }

  html.main([attribute.class("panel")], [
    html.h1([], [html.text("Sign In")]),
    error_message,
    html.form(
      [
        attribute.action("/sign_in"),
        attribute.method("post"),
        attribute.attribute(
          "style",
          "display: grid; gap: 12px; margin-top: 16px;",
        ),
      ],
      [
        html.p([attribute.class("muted")], [
          html.text("Demo sign-in code: A1Z9Q"),
        ]),
        html.input([
          attribute.type_("hidden"),
          attribute.name("return_to"),
          attribute.value(model.return_to),
        ]),
        html.label([], [
          html.text("Email"),
          html.input([
            attribute.name("email"),
            attribute.value("admin@example.com"),
            attribute.autocomplete("email"),
          ]),
        ]),
        html.label([], [
          html.text("Sign-in code"),
          html.input([
            attribute.name("code"),
            attribute.value("A1Z9Q"),
            attribute.autocomplete("one-time-code"),
          ]),
        ]),
        html.button([], [html.text("Sign In")]),
      ],
    ),
  ])
}
