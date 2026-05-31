import birdie
import gleam/string
import lustre/element as lustre_element
import server/admin/mount as admin_mount
import server/public/mount as public_mount
import support/test_db

pub fn ssr_public_games_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  public_mount.ssr_view(db:, path: "/games", can_access_admin: False)
  |> to_snapshot
  |> birdie.snap(title: "ssr public games")
}

pub fn ssr_public_game_detail_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  public_mount.ssr_view(db:, path: "/games/1", can_access_admin: False)
  |> to_snapshot
  |> birdie.snap(title: "ssr public game detail")
}

pub fn ssr_public_standings_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  public_mount.ssr_view(db:, path: "/standings", can_access_admin: False)
  |> to_snapshot
  |> birdie.snap(title: "ssr public standings")
}

pub fn ssr_public_team_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  public_mount.ssr_view(
    db:,
    path: "/teams/toronto-towers",
    can_access_admin: False,
  )
  |> to_snapshot
  |> birdie.snap(title: "ssr public team")
}

pub fn ssr_public_sign_in_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  public_mount.ssr_view(db:, path: "/sign_in", can_access_admin: False)
  |> to_snapshot
  |> birdie.snap(title: "ssr public sign in")
}

pub fn ssr_public_not_found_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  public_mount.ssr_view(db:, path: "/missing", can_access_admin: False)
  |> to_snapshot
  |> birdie.snap(title: "ssr public not found")
}

pub fn ssr_admin_games_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  admin_mount.ssr_view(db:, path: "/admin/games")
  |> to_snapshot
  |> birdie.snap(title: "ssr admin games")
}

pub fn ssr_admin_not_found_snapshot_test() -> Nil {
  let assert Ok(db) = test_db.setup()

  admin_mount.ssr_view(db:, path: "/admin/missing")
  |> to_snapshot
  |> birdie.snap(title: "ssr admin not found")
}

fn to_snapshot(view) -> String {
  view
  |> lustre_element.to_string
  |> string.replace(each: "><", with: ">\n<")
}
