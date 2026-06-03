import gleam/dynamic/decode
import gleam/option.{type Option}
import sqlight

/// Generated from src/server/sql/standings/list_standings.sql
pub type ListStandingsRow {
  ListStandingsRow(
    team_code: Option(String),
    team_name: String,
    slug: String,
    wins: Int,
    losses: Int,
    points_for: Int,
    points_against: Int,
  )
}

/// Generated from src/server/sql/standings/list_standings.sql
pub fn list_standings(
  db db: sqlight.Connection,
) -> Result(List(ListStandingsRow), sqlight.Error) {
  sqlight.query(
    "SELECT teams.code AS team_code, teams.name AS team_name, teams.slug, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code AND games.home_score > games.away_score THEN 1 WHEN games.final = 1 AND games.away_code = teams.code AND games.away_score > games.home_score THEN 1 ELSE 0 END), 0) AS wins, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code AND games.home_score < games.away_score THEN 1 WHEN games.final = 1 AND games.away_code = teams.code AND games.away_score < games.home_score THEN 1 ELSE 0 END), 0) AS losses, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code THEN games.home_score WHEN games.final = 1 AND games.away_code = teams.code THEN games.away_score ELSE 0 END), 0) AS points_for, COALESCE(SUM(CASE WHEN games.final = 1 AND games.home_code = teams.code THEN games.away_score WHEN games.final = 1 AND games.away_code = teams.code THEN games.home_score ELSE 0 END), 0) AS points_against FROM teams LEFT JOIN games ON games.home_code = teams.code OR games.away_code = teams.code GROUP BY teams.code, teams.name, teams.slug ORDER BY wins DESC, losses ASC, points_for DESC, teams.code ASC",
    on: db,
    with: [],
    expecting: {
      use team_code <- decode.field(0, decode.optional(decode.string))
      use team_name <- decode.field(1, decode.string)
      use slug <- decode.field(2, decode.string)
      use wins <- decode.field(3, decode.int)
      use losses <- decode.field(4, decode.int)
      use points_for <- decode.field(5, decode.int)
      use points_against <- decode.field(6, decode.int)
      decode.success(ListStandingsRow(
        team_code:,
        team_name:,
        slug:,
        wins:,
        losses:,
        points_for:,
        points_against:,
      ))
    },
  )
}
