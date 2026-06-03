import gleam/bytes_tree
import gleam/erlang/process
import gleam/http/request
import gleam/http/response
import gleam/string
import gleeunit/should
import mist
import server/broadcast
import server/public/mount as public_mount
import server/transport
import support/test_db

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
  let assert Ok(db) = test_db.setup()

  let port = 19_876

  let registry = broadcast.spawn_registry()
  let assert Ok(started) =
    mist.new(fn(req) {
      case request.path_segments(req) {
        ["lustre", "ws", "public"] -> {
          let path = case transport.extract_path(req) {
            Ok(p) -> p
            Error(Nil) -> "/"
          }
          transport.ws_handler(
            path,
            public_mount.app(db, registry, can_access_admin: False),
            public_mount.RuntimeClosed,
          )(req)
        }
        _ ->
          response.new(404)
          |> response.set_body(mist.Bytes(bytes_tree.from_string("Not found")))
      }
    })
    |> mist.port(port)
    |> mist.bind("localhost")
    |> mist.start()

  // Connect with path=/games/1 which exists in seed data.
  // Read up to 10 frames to allow the runtime to process the init effect.
  let ws_result = ws_connect_and_read("localhost", port, "/games/1", 10)

  process.send_exit(to: started.pid)

  let assert Ok(frames) = ws_result
  should.equal(string.contains(frames, "Toronto Towers"), True)

  Nil
}

@external(erlang, "ws_client_ffi", "connect_and_read")
fn ws_connect_and_read(
  host: String,
  port: Int,
  path: String,
  max_frames: Int,
) -> Result(String, String)
