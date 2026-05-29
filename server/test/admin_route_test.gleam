import generated/routes/admin.{AdminGames, NotFound}
import gleeunit/should

pub fn admin_root_parses_as_admin_games_test() -> Nil {
  should.equal(admin.parse_path("/admin"), AdminGames)
}

pub fn admin_games_parses_as_admin_games_test() -> Nil {
  should.equal(admin.parse_path("/admin/games"), AdminGames)
}

pub fn non_admin_path_returns_not_found_test() -> Nil {
  should.equal(admin.parse_path("/other"), NotFound)
}

pub fn admin_with_query_string_test() -> Nil {
  should.equal(admin.parse_path("/admin/games?x=1"), AdminGames)
}
