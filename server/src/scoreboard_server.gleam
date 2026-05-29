//// Scoreboard server-component app.
////
//// Two mounts enter through one Mist server:
//// - public: read-only score pages
//// - admin: authenticated score desk with form POST actions

import envoy
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/result
import mist
import server/app
import sqlight

pub fn main() -> Nil {
  let assert Ok(db) = sqlight.open("db/scoreboard.db")
  let port = server_port()

  io.println("Listening on http://localhost:" <> int.to_string(port))
  let assert Ok(_) =
    mist.new(fn(req) { app.handle(req: req, db: db) })
    |> mist.port(port)
    |> mist.start
  process.sleep_forever()
}

fn server_port() -> Int {
  envoy.get("PORT")
  |> result.unwrap("8080")
  |> int.parse
  |> result.unwrap(8080)
}
