import gleam/bytes_tree
import gleam/erlang/process.{type Subject}
import gleam/http/request
import gleam/http/response.{type Response}
import gleam/io
import gleam/json
import gleam/list
import gleam/option.{type Option, Some}
import gleam/result
import gleam/string
import lustre.{type RuntimeMessage}
import lustre/server_component.{type ClientMessage}
import mist.{type WebsocketConnection, type WebsocketMessage}

type WsState(message) {
  WsState(
    runtime_subject: Subject(RuntimeMessage(message)),
    client_subject: Subject(ClientMessage(message)),
  )
}

/// Creates a Mist WebSocket handler that starts one Lustre server component
/// runtime per connection and bridges messages between the browser client
/// runtime and the component.
///
/// The runtime is started before the WebSocket upgrade. If the upgrade is
/// rejected by Mist (e.g. a plain GET), the runtime is shut down immediately
/// to avoid a leak.
///
pub fn ws_handler(
  initial_path initial_path: String,
  app app: lustre.App(String, model, message),
  on_close on_close: message,
) -> fn(request.Request(mist.Connection)) -> Response(mist.ResponseData) {
  fn(req) {
    case lustre.start_server_component(app, with: initial_path) {
      Ok(runtime) -> {
        let runtime_subject = server_component.subject(runtime)
        let resp =
          mist.websocket(
            request: req,
            handler: handle_message,
            on_init: fn(_conn) { init_runtime(runtime_subject:) },
            on_close: fn(state) { cleanup_runtime(state, on_close) },
          )
        ensure_upgraded(resp, runtime_subject)
      }
      Error(err) -> {
        io.println("transport: cannot start runtime: " <> string.inspect(err))
        response.new(500)
        |> response.set_body(
          mist.Bytes(bytes_tree.from_string("Cannot start runtime")),
        )
      }
    }
  }
}

fn ensure_upgraded(
  resp: Response(mist.ResponseData),
  runtime_subject: Subject(RuntimeMessage(message)),
) -> Response(mist.ResponseData) {
  case resp {
    response.Response(body: mist.Websocket, ..) -> resp
    _ -> {
      process.send(runtime_subject, lustre.shutdown())
      resp
    }
  }
}

fn cleanup_runtime(state: WsState(message), on_close: message) -> Nil {
  process.send(state.runtime_subject, lustre.dispatch(on_close))
  process.send(
    state.runtime_subject,
    server_component.deregister_subject(state.client_subject),
  )
  process.send(state.runtime_subject, lustre.shutdown())
  Nil
}

fn init_runtime(
  runtime_subject runtime_subject: Subject(RuntimeMessage(message)),
) -> #(WsState(message), Option(process.Selector(ClientMessage(message)))) {
  let client_subject = process.new_subject()
  process.send(
    runtime_subject,
    server_component.register_subject(client_subject),
  )
  let selector = process.new_selector()
  let selector = process.select(selector, client_subject)
  let state = WsState(runtime_subject:, client_subject:)
  #(state, Some(selector))
}

fn handle_message(
  state state: WsState(message),
  msg msg: WebsocketMessage(ClientMessage(message)),
  conn conn: WebsocketConnection,
) -> mist.Next(WsState(message), ClientMessage(message)) {
  case msg {
    mist.Text(text) ->
      handle_text(runtime_subject: state.runtime_subject, text:, state:)

    mist.Custom(client_msg) -> handle_custom(client_msg:, conn:, state:)

    mist.Closed | mist.Shutdown -> mist.stop()

    _ -> mist.continue(state)
  }
}

fn handle_text(
  runtime_subject runtime_subject: Subject(RuntimeMessage(message)),
  text text: String,
  state state: WsState(message),
) -> mist.Next(WsState(message), ClientMessage(message)) {
  case
    json.parse(from: text, using: server_component.runtime_message_decoder())
  {
    Ok(runtime_msg) -> process.send(runtime_subject, runtime_msg)
    Error(err) ->
      io.println(
        "transport: cannot decode browser message: " <> string.inspect(err),
      )
  }
  mist.continue(state)
}

fn handle_custom(
  client_msg client_msg: ClientMessage(message),
  conn conn: WebsocketConnection,
  state state: WsState(message),
) -> mist.Next(WsState(message), ClientMessage(message)) {
  let json_msg = server_component.client_message_to_json(client_msg)
  case mist.send_text_frame(conn, json.to_string(json_msg)) {
    Ok(Nil) -> Nil
    Error(reason) ->
      io.println("transport: send failed: " <> string.inspect(reason))
  }
  mist.continue(state)
}

/// Extract the initial browser path from a WebSocket upgrade request.
///
pub fn extract_path(
  req: request.Request(mist.Connection),
) -> Result(String, Nil) {
  req
  |> request.get_query
  |> result.try(fn(pairs) { extract_path_from_query(pairs) })
}

/// Extract the `path` value from a list of query string pairs.
///
pub fn extract_path_from_query(
  pairs: List(#(String, String)),
) -> Result(String, Nil) {
  list.find_map(pairs, fn(pair) {
    case pair.0 {
      "path" -> Ok(pair.1)
      _ -> Error(Nil)
    }
  })
}
