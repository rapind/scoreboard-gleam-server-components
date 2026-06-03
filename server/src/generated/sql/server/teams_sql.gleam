import gleam/dynamic/decode
import gleam/option.{type Option}
import sqlight

/// Generated from src/server/sql/teams/get_team_by_slug.sql
pub type GetTeamBySlugRow {
  GetTeamBySlugRow(
    code: Option(String),
    name: String,
    slug: String,
    wins: Int,
    losses: Int,
    points_for: Int,
    points_against: Int,
  )
}

/// Generated from src/server/sql/teams/get_team_by_slug.sql
pub fn get_team_by_slug(
  db db: sqlight.Connection,
  slug slug: String,
) -> Result(List(GetTeamBySlugRow), sqlight.Error) {
  sqlight.query(
    "SELECT teams.code, teams.name, teams.slug, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code AND games.home_score > games.away_score THEN 1 WHEN games.final = 1 AND games.away_code = teams.code AND games.away_score > games.home_score THEN 1 ELSE 0 END), 0) AS wins, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code AND games.home_score < games.away_score THEN 1 WHEN games.final = 1 AND games.away_code = teams.code AND games.away_score < games.home_score THEN 1 ELSE 0 END), 0) AS losses, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code THEN games.home_score WHEN games.final = 1 AND games.away_code = teams.code THEN games.away_score ELSE 0 END), 0) AS points_for, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code THEN games.away_score WHEN games.final = 1 AND games.away_code = teams.code THEN games.home_score ELSE 0 END), 0) AS points_against FROM teams LEFT JOIN games ON games.home_code = teams.code OR games.away_code = teams.code WHERE teams.slug = ?1 GROUP BY teams.code, teams.name, teams.slug",
    on: db,
    with: [sqlight.text(slug)],
    expecting: {
      use code <- decode.field(0, decode.optional(decode.string))
      use name <- decode.field(1, decode.string)
      use slug <- decode.field(2, decode.string)
      use wins <- decode.field(3, decode.int)
      use losses <- decode.field(4, decode.int)
      use points_for <- decode.field(5, decode.int)
      use points_against <- decode.field(6, decode.int)
      decode.success(GetTeamBySlugRow(
        code:,
        name:,
        slug:,
        wins:,
        losses:,
        points_for:,
        points_against:,
      ))
    },
  )
}

/// Generated from src/server/sql/teams/list_teams.sql
pub type ListTeamsRow {
  ListTeamsRow(code: Option(String), name: String, slug: String)
}

/// Generated from src/server/sql/teams/list_teams.sql
pub fn list_teams(
  db db: sqlight.Connection,
) -> Result(List(ListTeamsRow), sqlight.Error) {
  sqlight.query(
    "SELECT code, name, slug FROM teams ORDER BY code",
    on: db,
    with: [],
    expecting: {
      use code <- decode.field(0, decode.optional(decode.string))
      use name <- decode.field(1, decode.string)
      use slug <- decode.field(2, decode.string)
      decode.success(ListTeamsRow(code:, name:, slug:))
    },
  )
}
