import server/broadcast
import server/config
import server/session
import sqlight

pub type ServerContext {
  ServerContext(
    db: sqlight.Connection,
    session: session.Session,
    registry: broadcast.Registry,
  )
}

/// Create a new ServerContext, reading SCOREBOARD_SECRET_KEY_BASE from env.
pub fn new(
  db: sqlight.Connection,
) -> Result(ServerContext, config.SecretKeyError) {
  case config.secret_key() {
    Ok(key) ->
      Ok(ServerContext(
        db:,
        session: session.new(key),
        registry: broadcast.spawn_registry(),
      ))
    Error(error) -> Error(error)
  }
}

/// Create a new ServerContext with a given 32-byte key (for tests).
pub fn new_with_key(
  db db: sqlight.Connection,
  key key: BitArray,
) -> ServerContext {
  ServerContext(
    db:,
    session: session.new(key),
    registry: broadcast.spawn_registry(),
  )
}

pub fn key_error_message(error: config.SecretKeyError) -> String {
  config.secret_key_error_message(error)
}
