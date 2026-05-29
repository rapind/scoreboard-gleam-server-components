import gleam/bytes_tree
import gleam/erlang/process
import gleam/http/request
import gleam/http/response
import gleam/string
import gleeunit/should
import mist
import server/public/mount as public_mount
import server/transport

pub fn extract_path_from_query_test() -> Nil {
  let result = transport.extract_path_from_query([#("path", "/games/42")])
  should.equal(result, Ok("/games/42"))
}

pub fn extract_path_missing_returns_error_test() -> Nil {
  let result = transport.extract_path_from_query([])
  should.equal(result, Error(Nil))
}

pub fn extract_path_with_other_params_test() -> Nil {
  let result =
    transport.extract_path_from_query([
      #("csrf-token", "abc123"),
      #("path", "/admin"),
    ])
  should.equal(result, Ok("/admin"))
}

pub fn extract_path_with_root_path_test() -> Nil {
  let result = transport.extract_path_from_query([#("path", "/")])
  should.equal(result, Ok("/"))
}

pub fn websocket_connect_receives_mount_json_test() -> Nil {
  let port = 19_876

  let assert Ok(started) =
    mist.new(fn(req) {
      case request.path_segments(req) {
        ["lustre", "ws", "public"] -> {
          let path = case transport.extract_path(req) {
            Ok(p) -> p
            Error(Nil) -> "/"
          }
          transport.ws_handler(path, public_mount.app())(req)
        }
        _ ->
          response.new(404)
          |> response.set_body(mist.Bytes(bytes_tree.from_string("Not found")))
      }
    })
    |> mist.port(port)
    |> mist.bind("localhost")
    |> mist.start()

  let ws_result = ws_connect_and_read("localhost", port)

  process.send_exit(to: started.pid)

  case ws_result {
    Ok(text) -> should.equal(string.contains(text, "/games/42"), True)
    Error(_) -> panic as "WS connect failed"
  }

  Nil
}

@external(erlang, "ws_client_ffi", "connect_and_read")
fn ws_connect_and_read(host: String, port: Int) -> Result(String, String)
