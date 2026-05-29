import gleam/string

pub type MountType {
  PublicMount
  AdminMount
}

/// Determine which mount a server component element belongs to
/// by inspecting its WebSocket route.
pub fn classify_mount(route: String) -> MountType {
  case string.starts_with(route, "/lustre/ws/admin") {
    True -> AdminMount
    _ -> PublicMount
  }
}

/// Whether a link click should be intercepted by the given mount.
pub fn should_intercept(mount mount: MountType, path path: String) -> Bool {
  case mount {
    PublicMount -> is_public_route(path) && !is_admin_route(path)
    AdminMount -> is_admin_route(path)
  }
}

fn is_admin_route(path: String) -> Bool {
  path == "/admin" || string.starts_with(path, "/admin/")
}

fn is_public_route(path: String) -> Bool {
  let segments = string.split(path, "/")
  case segments {
    ["", ""] -> True
    // "/"
    ["", "games"] -> True
    ["", "games", ..] -> True
    ["", "standings"] -> True
    ["", "teams", ..] -> True
    ["", "sign_in"] -> True
    _ -> False
  }
}
