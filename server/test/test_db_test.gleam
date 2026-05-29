import gleam/dynamic/decode
import gleam/result
import gleeunit/should
import simplifile
import sqlight
import support/test_db

pub fn seeded_row_counts_present_in_clone_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  let assert Ok(user_count) = query_count(db, "users")
  let assert Ok(team_count) = query_count(db, "teams")
  let assert Ok(game_count) = query_count(db, "games")

  should.equal(user_count, 2)
  should.equal(team_count, 6)
  should.equal(game_count, 15)

  let _ = sqlight.close(db)
  Nil
}

pub fn two_setups_return_isolated_databases_test() -> Nil {
  let assert Ok(first) = test_db.setup()
  let assert Ok(second) = test_db.setup()

  // Insert a row in first, verify it does not appear in second.
  let assert Ok(_) =
    sqlight.exec(
      "INSERT INTO users (email, password_hash, sign_in_code_hash, role) VALUES ('isolated@test.com', 'x', 'x', 'fan')",
      on: first,
    )

  let assert Ok(count_first) = query_count(first, "users")
  let assert Ok(count_second) = query_count(second, "users")

  should.equal(count_first, 3)
  should.equal(count_second, 2)

  let _ = sqlight.close(first)
  let _ = sqlight.close(second)
  Nil
}

pub fn foreign_keys_enforced_on_clone_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  // Insert a game referencing a non-existent home_code should fail.
  let result =
    sqlight.exec(
      "INSERT INTO games (home_code, away_code) VALUES ('NOPE', 'TOR')",
      on: db,
    )

  case result {
    Ok(_) -> panic as "expected foreign key violation"
    Error(_) -> Nil
  }

  let _ = sqlight.close(db)
  Nil
}

pub fn stale_template_rebuilt_on_first_setup_test() -> Nil {
  let template_path = "db/scoreboard-test-template.db"

  // Write a stale SQLite database in place of the template.
  let _ = simplifile.delete(template_path)
  let assert Ok(stale_db) = sqlight.open(template_path)
  let _ = sqlight.exec("CREATE TABLE stale_marker (x INTEGER)", on: stale_db)
  let _ = sqlight.close(stale_db)

  // Clear the persistent_term cache so setup rebuilds.
  test_db.reset_cache()

  // setup() must rebuild the template and return seeded data.
  let assert Ok(db) = test_db.setup()
  let assert Ok(user_count) = query_count(db, "users")
  should.equal(user_count, 2)

  let _ = sqlight.close(db)
  Nil
}

fn query_count(
  db: sqlight.Connection,
  table: String,
) -> Result(Int, sqlight.Error) {
  sqlight.query("SELECT count(*) FROM " <> table, on: db, with: [], expecting: {
    use count <- decode.field(0, decode.int)
    decode.success(count)
  })
  |> result.map(fn(rows) {
    case rows {
      [c, ..] -> c
      _ -> 0
    }
  })
}
