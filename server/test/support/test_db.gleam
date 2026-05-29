import gleam/result
import marmot.{type ResetError}
import sqlight.{type Connection}

const template_path = "db/scoreboard-test-template.db"

pub type SetupError {
  ResetFailed(reason: ResetError)
  CloneFailed
}

/// Returns a fresh in-memory SQLite connection cloned from a cached template.
///
/// On the first call per BEAM run, the template is always rebuilt with
/// `marmot.reset` under an ETS lock. The open connection is cached in
/// `persistent_term` and cloned for every call. Each clone is an independent
/// in-memory database with foreign keys enabled.
///
/// See ADR 0015.
///
pub fn setup() -> Result(Connection, SetupError) {
  use _ <- result.try(ensure_template())
  clone() |> result.map_error(fn(_) { CloneFailed })
}

fn ensure_template() -> Result(Nil, SetupError) {
  case prepare_template(template_path) {
    1 ->
      case
        marmot.reset(template_path)
        |> result.map_error(ResetFailed)
      {
        Ok(_) -> {
          build_done(template_path)
          Ok(Nil)
        }
        Error(error) -> {
          build_failed()
          Error(error)
        }
      }
    _ -> Ok(Nil)
  }
}

@external(erlang, "test_db_ffi", "prepare_template")
fn prepare_template(path: String) -> Int

@external(erlang, "test_db_ffi", "build_done")
fn build_done(path: String) -> Nil

@external(erlang, "test_db_ffi", "build_failed")
fn build_failed() -> Nil

@external(erlang, "test_db_ffi", "clone")
fn clone() -> Result(Connection, Nil)

@external(erlang, "test_db_ffi", "reset_cache")
pub fn reset_cache() -> Nil
