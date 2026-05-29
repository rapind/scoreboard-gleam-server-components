import gleam/erlang/process.{type Selector, type Subject}
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/json
import gleam/option.{type Option, Some}
import lustre
import lustre/server_component
import mist.{type Connection, type ResponseData}

pub type Socket(message) {
  Socket(
    component: lustre.Runtime(message),
    self: Subject(server_component.ClientMessage(message)),
  )
}

type SocketMessage(message) =
  server_component.ClientMessage(message)

pub fn serve(
  req req: Request(Connection),
  component component: lustre.App(Nil, model, message),
) -> Response(ResponseData) {
  mist.websocket(
    req,
    handler(component),
    on_init(component),
    on_close,
  )
}

fn on_init(
  component: lustre.App(Nil, model, message),
) -> fn(Connection) -> #(Socket(message), Option(Selector(SocketMessage(message)))) {
  fn(_conn) {
    let assert Ok(runtime) = lustre.start_server_component(component, Nil)
    let self = process.new_subject()
    let selector =
      process.new_selector()
      |> process.select(self)
    server_component.register_subject(self)
    |> lustre.send(to: runtime)
    #(Socket(component: runtime, self:), Some(selector))
  }
}

fn handler(
  _component: lustre.App(Nil, model, message),
) -> fn(Socket(message), mist.WebsocketMessage(SocketMessage(message)), mist.WebsocketConnection) -> mist.Next(Socket(message), SocketMessage(message)) {
  fn(state, socket_message, connection) {
    case socket_message {
      mist.Text(text) -> {
        case json.parse(text, server_component.runtime_message_decoder()) {
          Ok(runtime_message) -> lustre.send(state.component, runtime_message)
          Error(_) -> Nil
        }
        mist.continue(state)
      }
      mist.Custom(client_message) -> {
        let json = server_component.client_message_to_json(client_message)
        let assert Ok(_) = mist.send_text_frame(connection, json.to_string(json))
        mist.continue(state)
      }
      mist.Binary(_) -> mist.continue(state)
      mist.Closed | mist.Shutdown -> mist.stop()
    }
  }
}

fn on_close(state: Socket(message)) -> Nil {
  lustre.shutdown()
  |> lustre.send(to: state.component)
}
