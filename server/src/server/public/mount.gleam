import lustre
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html

pub type Model {
  Model(path: String)
}

pub type Message {
  NoOp
}

fn init(path: String) -> #(Model, Effect(Message)) {
  #(Model(path:), effect.none())
}

fn update(model model: Model, msg msg: Message) -> #(Model, Effect(Message)) {
  let NoOp = msg
  #(model, effect.none())
}

fn view(model: Model) -> Element(Message) {
  html.div([], [
    html.text("Public Mount: path " <> model.path),
  ])
}

pub fn app() -> lustre.App(String, Model, Message) {
  lustre.application(init, update, view)
}
