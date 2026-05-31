import generated/routes/admin.{AdminGames, AdminHome, NotFound}
import gleeunit/should

pub fn admin_root_parses_as_admin_home_test() -> Nil {
  should.equal(admin.parse_path("/admin"), AdminHome)
}

pub fn admin_games_parses_as_admin_games_test() -> Nil {
  should.equal(admin.parse_path("/admin/games"), AdminGames)
}

pub fn non_admin_path_returns_not_found_test() -> Nil {
  should.equal(admin.parse_path("/other"), NotFound)
}

pub fn admin_not_found_path_parses_as_not_found_test() -> Nil {
  should.equal(admin.parse_path("/admin/not_found"), NotFound)
}

pub fn admin_with_query_string_test() -> Nil {
  should.equal(admin.parse_path("/admin/games?x=1"), AdminGames)
}

pub fn route_to_path_builds_admin_home_path_test() -> Nil {
  should.equal(admin.route_to_path(AdminHome), "/admin")
}

pub fn route_to_path_builds_admin_games_path_test() -> Nil {
  should.equal(admin.route_to_path(AdminGames), "/admin/games")
}

pub fn route_to_path_builds_not_found_path_test() -> Nil {
  should.equal(admin.route_to_path(NotFound), "/admin/not_found")
}

pub fn helper_builds_admin_home_path_test() -> Nil {
  should.equal(admin.admin_home_route(), AdminHome)
  should.equal(admin.admin_home_path(), "/admin")
}

pub fn helper_builds_admin_games_path_test() -> Nil {
  should.equal(admin.admin_games_route(), AdminGames)
  should.equal(admin.admin_games_path(), "/admin/games")
}

pub fn helper_builds_not_found_path_test() -> Nil {
  should.equal(admin.not_found_route(), NotFound)
  should.equal(admin.not_found_path(), "/admin/not_found")
}

pub fn route_to_url_builds_absolute_admin_games_url_test() -> Nil {
  should.equal(
    admin.route_to_url(route: AdminGames, origin: "https://scores.test/"),
    "https://scores.test/admin/games",
  )
}

pub fn helper_builds_admin_home_url_test() -> Nil {
  should.equal(
    admin.admin_home_url(origin: "https://scores.test/"),
    "https://scores.test/admin",
  )
}

pub fn helper_builds_admin_games_url_test() -> Nil {
  should.equal(
    admin.admin_games_url(origin: "https://scores.test/"),
    "https://scores.test/admin/games",
  )
}

pub fn helper_builds_not_found_url_test() -> Nil {
  should.equal(
    admin.not_found_url(origin: "https://scores.test/"),
    "https://scores.test/admin/not_found",
  )
}
