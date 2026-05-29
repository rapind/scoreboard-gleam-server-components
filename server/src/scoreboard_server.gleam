import envoy
import gleam/bit_array
import gleam/bytes_tree
import gleam/erlang/application
import gleam/erlang/process
import gleam/http
import gleam/http/request
import gleam/http/response.{type Response}
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/result
import gleam/string
import gleam/uri
import lustre/attribute
import lustre/element
import lustre/element/html
import lustre/server_component
import mist
import server/admin/mount as admin_mount
import server/auth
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
    mist.new(fn(req) {
      handle_request(server_context: server_context, req: req)
    })
    |> mist.port(port)
    |> mist.bind("0.0.0.0")
    |> mist.start()

  io.println("Scoreboard server running on port " <> int.to_string(port))
  process.sleep_forever()
}

pub fn handle_request(
  server_context server_context: context.ServerContext,
  req req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  case req.method, request.path_segments(req) {
    http.Get, ["lustre-runtime", "lustre-server-component.mjs"] ->
      serve_lustre_runtime_file("lustre-server-component.mjs")

    http.Get, ["lustre-runtime", "lustre-server-component.min.mjs"] ->
      serve_lustre_runtime_file("lustre-server-component.min.mjs")

    http.Get, ["lustre", "ws", "public"] -> ws_public(server_context, req)

    http.Get, ["lustre", "ws", "admin"] -> ws_admin(server_context, req)

    http.Get, ["js", ..] -> serve_client_file(req)

    http.Post, ["sign_in"] -> handle_sign_in_post(server_context, req)

    http.Post, ["sign_out"] -> handle_sign_out(req)

    http.Get, ["admin", ..] -> handle_admin_path(server_context, req)

    http.Get, _ -> serve_public_document(req)

    _, _ -> not_found()
  }
}

fn serve_client_file(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path_segments = request.path_segments(req)
  let rest = list.drop(path_segments, 1)
  let relative_path = string.join(rest, "/")
  // Only serve .mjs files; reject build artifacts (.erl, .beam, cache, etc.)
  case string.ends_with(relative_path, ".mjs") {
    False -> not_found()
    True ->
      case list.any(rest, fn(s: String) { s == ".." }) {
        True -> not_found()
        False -> serve_client_build_file(relative_path)
      }
  }
}

fn serve_client_build_file(
  relative_path: String,
) -> Response(mist.ResponseData) {
  // Serve from the root of the JS build output so relative imports
  // (e.g. ../gleam_stdlib/…) resolve correctly in the browser.
  let base_dir = "../client/build/dev/javascript/"
  let full_path = base_dir <> relative_path
  case mist.send_file(full_path, offset: 0, limit: option.None) {
    Ok(body) -> {
      let content_type = case
        string.ends_with(relative_path, ".mjs")
        || string.ends_with(relative_path, ".js")
      {
        True -> "text/javascript"
        False -> "application/octet-stream"
      }
      response.new(200)
      |> response.set_header("content-type", content_type)
      |> response.set_body(body)
    }
    Error(error) -> {
      io.println_error(
        "client: failed to serve file: " <> string.inspect(error),
      )
      not_found()
    }
  }
}

fn not_found() -> Response(mist.ResponseData) {
  response.new(404)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("Not found")))
}

fn redirect(to: String) -> Response(mist.ResponseData) {
  response.new(302)
  |> response.set_header("location", to)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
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
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case transport.extract_path(req) {
    Ok(p) -> p
    Error(Nil) -> "/"
  }

  transport.ws_handler(
    path,
    public_mount.app(server_context.db, server_context.registry),
  )(req)
}

fn serve_public_document(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = "/" <> string.join(request.path_segments(req), "/")
  let route = "/lustre/ws/public?path=" <> uri.percent_encode(path)

  let html =
    html.html([], [
      html.head([], [
        html.meta([attribute.attribute("charset", "utf-8")]),
        html.title([], "Scoreboard"),
      ]),
      html.body([], [
        server_component.element(
          [
            server_component.route(route),
            attribute.attribute("path", path),
            server_component.method(server_component.WebSocket),
          ],
          [],
        ),
        html.script(
          [
            attribute.attribute(
              "src",
              "/lustre-runtime/lustre-server-component.mjs",
            ),
            attribute.type_("module"),
          ],
          "",
        ),
        html.script(
          [attribute.type_("module")],
          "import { main } from \"/js/client/client.mjs\";\nmain();",
        ),
      ]),
    ])
    |> element.to_document_string

  response.new(200)
  |> response.set_header("content-type", "text/html; charset=utf-8")
  |> response.set_body(mist.Bytes(bytes_tree.from_string(html)))
}

fn serve_admin_document(path: String) -> Response(mist.ResponseData) {
  let route = "/lustre/ws/admin?path=" <> uri.percent_encode(path)

  let html =
    html.html([], [
      html.head([], [
        html.meta([attribute.attribute("charset", "utf-8")]),
        html.title([], "Scoreboard Admin"),
      ]),
      html.body([], [
        server_component.element(
          [
            server_component.route(route),
            attribute.attribute("path", path),
            server_component.method(server_component.WebSocket),
          ],
          [],
        ),
        html.script(
          [
            attribute.attribute(
              "src",
              "/lustre-runtime/lustre-server-component.mjs",
            ),
            attribute.type_("module"),
          ],
          "",
        ),
        html.script(
          [attribute.type_("module")],
          "import { main } from \"/js/client/client.mjs\";\nmain();",
        ),
      ]),
    ])
    |> element.to_document_string

  response.new(200)
  |> response.set_header("content-type", "text/html; charset=utf-8")
  |> response.set_body(mist.Bytes(bytes_tree.from_string(html)))
}

fn handle_admin_path(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = "/" <> string.join(request.path_segments(req), "/")

  case check_admin_session(req, server_context) {
    Ok(_) -> serve_admin_document(path)
    Error(Nil) -> redirect("/sign_in?return_to=" <> uri.percent_encode(path))
  }
}

fn handle_sign_in_post(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  case mist.read_body(req, max_body_limit: 4096) {
    Ok(req_with_body) -> {
      case bit_array.to_string(req_with_body.body) {
        Ok(body_string) -> process_sign_in_body(server_context, body_string)
        Error(Nil) -> redirect_to_sign_in("/admin")
      }
    }
    Error(error) -> {
      io.println_error(
        "sign_in: failed to read body: " <> string.inspect(error),
      )
      redirect_to_sign_in("/admin")
    }
  }
}

fn process_sign_in_body(
  server_context: context.ServerContext,
  body_string: String,
) -> Response(mist.ResponseData) {
  case uri.parse_query(body_string) {
    Ok(pairs) -> verify_credentials(server_context, pairs)
    Error(Nil) -> redirect_to_sign_in("/admin")
  }
}

fn verify_credentials(
  server_context: context.ServerContext,
  pairs: List(#(String, String)),
) -> Response(mist.ResponseData) {
  let raw_return_to =
    find_pair(pairs, "return_to") |> result.unwrap(or: "/admin")
  let return_to = safe_admin_return_to(raw_return_to)

  case find_pair(pairs, "code") {
    Ok(code) ->
      case auth.verify_sign_in_code(db: server_context.db, code:) {
        Ok(user_id) ->
          issue_session(
            server_context: server_context,
            return_to: return_to,
            user_id: user_id,
          )
        Error(Nil) -> redirect_to_sign_in(return_to)
      }
    Error(Nil) -> redirect_to_sign_in(return_to)
  }
}

fn issue_session(
  server_context server_context: context.ServerContext,
  return_to return_to: String,
  user_id user_id: Int,
) -> Response(mist.ResponseData) {
  let signed =
    auth.sign_session(user_id: user_id, secret: server_context.hmac_secret)
  response.new(302)
  |> response.set_header("location", return_to)
  |> response.set_header(
    "set-cookie",
    "admin_session=" <> signed <> "; Path=/; HttpOnly; SameSite=Lax",
  )
  |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
}

fn handle_sign_out(
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case request.get_query(req) {
    Ok(pairs) ->
      find_pair(pairs, "return_to")
      |> result.unwrap(or: "/")
      |> safe_local_path
    Error(Nil) -> "/"
  }

  response.new(302)
  |> response.set_header("location", path)
  |> response.set_header(
    "set-cookie",
    "admin_session=; Path=/; Max-Age=0; HttpOnly; SameSite=Lax",
  )
  |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
}

fn ws_admin(
  server_context: context.ServerContext,
  req: request.Request(mist.Connection),
) -> Response(mist.ResponseData) {
  let path = case transport.extract_path(req) {
    Ok(p) -> p
    Error(Nil) -> "/admin"
  }

  case check_admin_session(req, server_context) {
    Ok(_) ->
      transport.ws_handler(
        path,
        admin_mount.app(server_context.db, server_context.registry),
      )(req)
    Error(Nil) ->
      response.new(403)
      |> response.set_body(mist.Bytes(bytes_tree.from_string("Unauthorized")))
  }
}

fn check_admin_session(
  req: request.Request(mist.Connection),
  server_context: context.ServerContext,
) -> Result(Int, Nil) {
  use header <- result.try(request.get_header(req, "cookie"))
  let cookies = auth.parse_cookie_header(header)
  use cookie_value <- result.try(auth.find_session(cookies))
  use user_id <- result.try(auth.verify_session(
    signed: cookie_value,
    secret: server_context.hmac_secret,
  ))
  case auth.verify_admin(db: server_context.db, user_id:) {
    True -> Ok(user_id)
    False -> Error(Nil)
  }
}

fn redirect_to_sign_in(return_to: String) -> Response(mist.ResponseData) {
  redirect("/sign_in?return_to=" <> uri.percent_encode(return_to))
}

fn find_pair(
  pairs: List(#(String, String)),
  name: String,
) -> Result(String, Nil) {
  list.find_map(pairs, fn(pair: #(String, String)) {
    case pair.0 {
      n if n == name -> Ok(pair.1)
      _ -> Error(Nil)
    }
  })
}

fn safe_admin_return_to(path: String) -> String {
  case path {
    "/admin" -> path
    _ ->
      case string.starts_with(path, "/admin/") {
        True -> path
        _ -> "/admin"
      }
  }
}

fn safe_local_path(path: String) -> String {
  case string.starts_with(path, "//") {
    True -> "/"
    _ ->
      case string.starts_with(path, "/") {
        True -> path
        _ -> "/"
      }
  }
}
