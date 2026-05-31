import gleam/list
import gleam/result
import gleam/string
import gleam/uri
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import sqlight

pub type Model {
  SignInForm(error: Bool, return_to: String)
}

pub type Message {
  NoOp
}

pub fn init(
  _db: sqlight.Connection,
  raw_path: String,
) -> #(Model, Effect(Message)) {
  let return_to = extract_return_to(raw_path)
  #(SignInForm(error: False, return_to:), effect.none())
}

pub fn update(
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  let NoOp = msg
  #(model, effect.none())
}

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

fn extract_return_to(raw_path: String) -> String {
  case string.split(raw_path, "?") {
    [_, query] ->
      case uri.parse_query(query) {
        Ok(pairs) ->
          list.find_map(pairs, fn(pair) {
            case pair.0 {
              "return_to" -> Ok(pair.1)
              _ -> Error(Nil)
            }
          })
          |> result.unwrap(or: "/admin/games")
        Error(Nil) -> "/admin/games"
      }
    _ -> "/admin/games"
  }
}
