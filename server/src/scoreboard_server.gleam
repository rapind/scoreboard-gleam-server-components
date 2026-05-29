import envoy
import gleam/bytes_tree
import gleam/erlang/application
import gleam/erlang/process
import gleam/http
import gleam/http/request
import gleam/http/response.{type Response}
import gleam/int
import gleam/io
import gleam/option
import gleam/string
import mist
import server/admin/mount as admin_mount
import server/context
import server/public/mount as public_mount
import server/transport
import sqlight

pub fn main() -> Nil {
  let assert Ok(db) = sqlight.open("db/scoreboard.db")
  let server_context = context.new(db)

  let port = case envoy.get("PORT") {
    Ok(p) ->
      case int.parse(p) {
        Ok(n) -> n
        Error(Nil) -> 8080
      }
    Error(Nil) -> 8080
  }

  let assert Ok(_) =
    mist.new(fn(req) { handle_request(server_context, req) })
    |> mist.port(port)
    |> mist.bind("0.0.0.0")
    |> mist.start()

  io.println("Scoreboard server running on port " <> int.to_string(port))
  process.sleep_forever()
}

fn handle_request(
  _server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  case req.method, request.path_segments(req) {
    http.Get, ["lustre-runtime", "lustre-server-component.mjs"] ->
      serve_lustre_runtime_file("lustre-server-component.mjs")

    http.Get, ["lustre-runtime", "lustre-server-component.min.mjs"] ->
      serve_lustre_runtime_file("lustre-server-component.min.mjs")

    http.Get, ["lustre", "ws", "public"] -> ws_public(req)

    http.Get, ["lustre", "ws", "admin"] -> ws_admin(req)

    _, _ -> not_found()
  }
}

fn not_found() -> Response(mist.ResponseData) {
  response.new(404)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("Not found")))
}

fn serve_lustre_runtime_file(filename: String) -> Response(mist.ResponseData) {
  case application.priv_directory("lustre") {
    Ok(dir) -> {
      let path = dir <> "/static/" <> filename
      case mist.send_file(path, offset: 0, limit: option.None) {
        Ok(body) ->
          response.new(200)
          |> response.set_header("content-type", "text/javascript")
          |> response.set_body(body)
        Error(file_error) -> {
          io.println("Cannot serve runtime: " <> string.inspect(file_error))
          response.new(500)
          |> response.set_body(
            mist.Bytes(bytes_tree.from_string("Cannot read runtime")),
          )
        }
      }
    }
    Error(Nil) ->
      response.new(500)
      |> response.set_body(
        mist.Bytes(bytes_tree.from_string("Cannot find Lustre priv directory")),
      )
  }
}

fn ws_public(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case transport.extract_path(req) {
    Ok(p) -> p
    Error(Nil) -> "/"
  }

  transport.ws_handler(path, public_mount.app())(req)
}

fn ws_admin(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case transport.extract_path(req) {
    Ok(p) -> p
    Error(Nil) -> "/admin"
  }

  transport.ws_handler(path, admin_mount.app())(req)
}
