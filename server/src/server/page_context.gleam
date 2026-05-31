//// Shared page context for generated Proute glue.
////
//// Generated Proute modules need one stable type to pass into page `init`,
//// `initial_model`, and context-aware `update` functions. In this example app
//// the page context is just the SQLite connection. A larger app could replace
//// this alias with a context type that carries multiple services.

import sqlight.{type Connection}

/// The context forwarded through generated page dispatch.
pub type PageContext =
  Connection
