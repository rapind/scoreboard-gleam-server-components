import gleeunit/should
import nav

pub fn classify_admin_mount_test() -> Nil {
  should.equal(
    nav.classify_mount("/lustre/ws/admin?path=%2Fadmin"),
    nav.AdminMount,
  )
}

pub fn classify_public_mount_test() -> Nil {
  should.equal(
    nav.classify_mount("/lustre/ws/public?path=%2Fgames"),
    nav.PublicMount,
  )
}

pub fn classify_other_route_defaults_public_test() -> Nil {
  should.equal(nav.classify_mount("/something/else"), nav.PublicMount)
}

pub fn public_mount_intercepts_games_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/games"), True)
}

pub fn public_mount_intercepts_game_detail_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/games/42"), True)
}

pub fn public_mount_intercepts_standings_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/standings"), True)
}

pub fn public_mount_intercepts_team_test() -> Nil {
  should.equal(
    nav.should_intercept(nav.PublicMount, "/teams/toronto-towers"),
    True,
  )
}

pub fn public_mount_intercepts_sign_in_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/sign_in"), True)
}

pub fn public_mount_intercepts_root_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/"), True)
}

pub fn public_mount_does_not_intercept_admin_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/admin"), False)
}

pub fn public_mount_does_not_intercept_admin_games_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/admin/games"), False)
}

pub fn public_mount_does_not_intercept_unknown_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/unknown"), False)
}

pub fn admin_mount_intercepts_admin_root_test() -> Nil {
  should.equal(nav.should_intercept(nav.AdminMount, "/admin"), False)
}

pub fn admin_mount_intercepts_admin_games_test() -> Nil {
  should.equal(nav.should_intercept(nav.AdminMount, "/admin/games"), True)
}

pub fn public_mount_does_not_intercept_games_with_suffix_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/gamesXYZ"), False)
}

pub fn public_mount_does_not_intercept_standings_with_suffix_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/standings-old"), False)
}

pub fn public_mount_does_not_intercept_sign_in_with_suffix_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/sign_inwhatever"), False)
}

pub fn public_mount_does_not_intercept_admin_with_suffix_test() -> Nil {
  should.equal(nav.should_intercept(nav.PublicMount, "/adminSomething"), False)
}

pub fn admin_mount_does_not_intercept_admin_with_suffix_test() -> Nil {
  should.equal(nav.should_intercept(nav.AdminMount, "/adminSomething"), False)
}

pub fn admin_mount_does_not_intercept_public_test() -> Nil {
  should.equal(nav.should_intercept(nav.AdminMount, "/games"), False)
}

pub fn admin_mount_does_not_intercept_root_test() -> Nil {
  should.equal(nav.should_intercept(nav.AdminMount, "/"), False)
}
