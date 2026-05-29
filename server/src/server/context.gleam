import sqlight

pub type ServerContext {
  ServerContext(db: sqlight.Connection)
}

pub fn new(db: sqlight.Connection) -> ServerContext {
  ServerContext(db:)
}
