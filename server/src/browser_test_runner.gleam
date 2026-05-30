import envoy
import gleam/bit_array
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/result
import mist
import scoreboard_server
import server/context
import sqlight

const test_key_b64 = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"

pub fn main() -> Nil {
  let port = case envoy.get("PORT") {
    Ok(p) -> int.parse(p) |> result.unwrap(or: 8080)
    Error(Nil) -> 8080
  }

  let db_path = case envoy.get("DB_PATH") {
    Ok(p) -> p
    Error(Nil) -> "db/browser-test.db"
  }

  let assert Ok(db) = sqlight.open(db_path)
  let assert Ok(key) = bit_array.base64_url_decode(test_key_b64)
  let server_context = context.new_with_key(db, key)

  let assert Ok(_) =
    mist.new(fn(req) {
      scoreboard_server.handle_request(server_context: server_context, req: req)
    })
    |> mist.port(port)
    |> mist.bind("localhost")
    |> mist.start()

  io.println("READY")
  io.println("BROWSER_TEST_PORT=" <> int.to_string(port))

  process.sleep_forever()
}
