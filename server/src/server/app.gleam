import gleam/bytes_tree
import gleam/erlang/application
import gleam/http.{Get, Post}
import gleam/http/request.{type Request, Request}
import gleam/http/response.{type Response}
import gleam/json
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import gleam/uri
import lustre/element
import mist.{type Connection, type ResponseData}
import server/admin_component
import server/auth
import server/component_socket
import server/public_component
import shared/route
import shared/view
import sqlight

pub fn handle(
  req req: Request(Connection),
  db db: sqlight.Connection,
) -> Response(ResponseData) {
  let Request(method: method, ..) = req
  case method, request.path_segments(req) {
    Get, [] -> redirect_to("/games")
    Get, ["games"] ->
      serve_component(
        title: "Scoreboard",
        route: public_socket_route(req, route.Games(team_filter(req))),
      )
    Get, ["games", raw_id] ->
      case int_from_string(raw_id) {
        Ok(id) ->
          serve_component(
            title: "Scoreboard",
            route: public_socket_route(req, route.Game(id:)),
          )
        Error(Nil) -> not_found()
      }
    Get, ["standings"] ->
      serve_component(
        title: "Standings",
        route: public_socket_route(req, route.Standings),
      )
    Get, ["teams", slug] ->
      serve_component(
        title: "Team",
        route: public_socket_route(req, route.Team(slug:)),
      )
    Get, ["sign_in"] -> redirect_to("/sign_in/password")
    Get, ["sign_in", "password"] ->
      serve_component(
        title: "Sign in",
        route: public_socket_route(req, route.SignIn(return_to(req))),
      )
    Post, ["sign_in"] -> sign_in(req, db)
    Get, ["sign_out"] -> sign_out()
    Get, ["admin"] -> redirect_to("/admin/games")
    Get, ["admin", "games"] ->
      case is_admin(req, db) {
        True ->
          serve_component(
            title: "Admin",
            route: admin_socket_route(req, route.AdminGames),
          )
        False -> redirect_to_sign_in(req) |> set_session_cookie(req)
      }
    Get, ["lustre", "runtime.mjs"] -> serve_lustre_runtime()
    Get, ["sc", "public"] -> public_socket(req, db)
    Get, ["sc", "admin"] -> admin_socket(req, db)
    _, _ -> not_found()
  }
}

fn public_socket(
  req: Request(Connection),
  db: sqlight.Connection,
) -> Response(ResponseData) {
  let route_ = case request_query(req) |> dict_get("route") {
    "games" -> route.Games(team_filter(req))
    "game" ->
      request_query(req)
      |> dict_get("id")
      |> int_from_string
      |> result.map(route.Game)
      |> result.unwrap(route.PublicNotFound)
    "standings" -> route.Standings
    "team" -> route.Team(slug: request_query(req) |> dict_get("slug"))
    "sign-in" -> route.SignIn(return_to(req))
    _ -> route.PublicNotFound
  }
  component_socket.serve(
    req:,
    component: public_component.component(db:, route: route_),
  )
}

fn admin_socket(
  req: Request(Connection),
  db: sqlight.Connection,
) -> Response(ResponseData) {
  case is_admin(req, db) {
    True ->
      component_socket.serve(
        req:,
        component: admin_component.component(db:, notice: notice(req)),
      )
    False -> forbidden()
  }
}

fn sign_in(
  req: Request(Connection),
  db: sqlight.Connection,
) -> Response(ResponseData) {
  let session_id = session_id(req)
  case read_form(req) {
    Ok(form) -> {
      let email = form |> dict_get("email")
      let password = form |> dict_get("password")
      let code = form |> dict_get("code")
      let target = form |> dict_get("return_to") |> safe_return_to
      case auth.verify_admin(db:, email:, password:, code:) {
        Ok(user_id) ->
          redirect_to(target)
          |> response.prepend_header(
            "set-cookie",
            auth.issue_cookie(session_id:, user_id:),
          )
          |> response.prepend_header(
            "set-cookie",
            auth.session_cookie(session_id:),
          )
        Error(Nil) ->
          redirect_to(
            "/sign_in/password?return_to=" <> uri.percent_encode(target),
          )
      }
    }
    Error(Nil) -> redirect_to("/sign_in/password")
  }
}

fn sign_out() -> Response(ResponseData) {
  redirect_to("/games")
  |> response.prepend_header("set-cookie", auth.clear_cookie())
}

fn serve_component(title title: String, route route: String) -> Response(ResponseData) {
  view.document(title, route)
  |> element.to_document_string_tree
  |> bytes_tree.from_string_tree
  |> fn(body) {
    response.new(200)
    |> response.set_header("content-type", "text/html; charset=utf-8")
    |> response.set_body(mist.Bytes(body))
  }
}

fn serve_lustre_runtime() -> Response(ResponseData) {
  let assert Ok(lustre_priv) = application.priv_directory("lustre")
  let file_path = lustre_priv <> "/static/lustre-server-component.mjs"
  case mist.send_file(file_path, offset: 0, limit: None) {
    Ok(file) ->
      response.new(200)
      |> response.set_header("content-type", "application/javascript")
      |> response.set_body(file)
    Error(_) -> not_found()
  }
}

fn public_socket_route(req: Request(Connection), route_: route.PublicRoute) -> String {
  let prefix = "/sc/public?"
  case route_ {
    route.Games(team_filter:) ->
      prefix <> "route=games" <> case team_filter {
        Some(team) -> "&team=" <> uri.percent_encode(team)
        None -> ""
      }
    route.Game(id:) -> prefix <> "route=game&id=" <> int.to_string(id)
    route.Standings -> prefix <> "route=standings"
    route.Team(slug:) -> prefix <> "route=team&slug=" <> uri.percent_encode(slug)
    route.SignIn(_) ->
      prefix <> "route=sign-in&return_to=" <> uri.percent_encode(return_to(req))
    route.PublicNotFound -> prefix <> "route=not-found"
  }
}

fn admin_socket_route(req: Request(Connection), route_: route.AdminRoute) -> String {
  case route_ {
    route.AdminGames ->
      "/sc/admin?route=games&notice=" <> uri.percent_encode(notice(req))
  }
}

fn is_admin(req: Request(Connection), db: sqlight.Connection) -> Bool {
  auth.authenticated_admin(
    db:,
    cookie_header: request.get_header(req, "cookie"),
    session_id: session_id(req),
  )
}

fn set_session_cookie(
  resp: Response(ResponseData),
  req: Request(Connection),
) -> Response(ResponseData) {
  response.prepend_header(resp, "set-cookie", auth.session_cookie(session_id(req)))
}

fn session_id(req: Request(Connection)) -> String {
  case request.get_header(req, "cookie") {
    Ok(cookie) -> auth.extract_session_id(cookie) |> result.unwrap(auth.new_session_id())
    Error(Nil) -> auth.new_session_id()
  }
}

fn redirect_to_sign_in(req: Request(Connection)) -> Response(ResponseData) {
  redirect_to(
    "/sign_in/password?return_to="
    <> uri.percent_encode(request_path_with_query(req)),
  )
}

fn request_path_with_query(req: Request(Connection)) -> String {
  let uri_ = request.to_uri(req)
  case uri_.query {
    Some(query) -> req.path <> "?" <> query
    None -> req.path
  }
}

fn team_filter(req: Request(Connection)) -> option.Option(String) {
  case request_query(req) |> dict_get("team") {
    "" -> None
    team -> Some(team)
  }
}

fn return_to(req: Request(Connection)) -> String {
  request_query(req)
  |> dict_get("return_to")
  |> safe_return_to
}

fn notice(req: Request(Connection)) -> String {
  request_query(req) |> dict_get("notice")
}

fn request_query(req: Request(Connection)) -> List(#(String, String)) {
  let uri_ = request.to_uri(req)
  case uri_.query {
    Some(query) -> uri.parse_query(query) |> result.unwrap([])
    None -> []
  }
}

fn dict_get(values: List(#(String, String)), key: String) -> String {
  list.key_find(values, key) |> result.unwrap("")
}

fn read_form(req: Request(Connection)) -> Result(List(#(String, String)), Nil) {
  use body_req <- result.try(
    mist.read_body(req, max_body_limit: 8192)
    |> result.replace_error(Nil),
  )
  use body <- result.try(bit_array.to_string(body_req.body))
  uri.parse_query(body) |> result.unwrap([]) |> Ok
}

fn int_from_string(value: String) -> Result(Int, Nil) {
  int.parse(value)
}

fn safe_return_to(path: String) -> String {
  case string.starts_with(path, "/") && !string.starts_with(path, "//") {
    True -> path
    False -> "/admin/games"
  }
}

fn redirect_to(path: String) -> Response(ResponseData) {
  response.new(303)
  |> response.set_header("location", path)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("")))
}

fn not_found() -> Response(ResponseData) {
  response.new(404)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("Not found")))
}

fn forbidden() -> Response(ResponseData) {
  response.new(403)
  |> response.set_body(mist.Bytes(bytes_tree.from_string("Forbidden")))
}
