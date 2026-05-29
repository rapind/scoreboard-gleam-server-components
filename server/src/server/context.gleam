import server/auth
import server/broadcast
import sqlight

pub type ServerContext {
  ServerContext(
    db: sqlight.Connection,
    hmac_secret: String,
    registry: broadcast.Registry,
  )
}

pub fn new(db: sqlight.Connection) -> ServerContext {
  let hmac_secret = auth.generate_secret()
  let registry = broadcast.spawn_registry()
  ServerContext(db:, hmac_secret:, registry:)
}
