import generated/sql/server/games_sql
import generated/sql/server/standings_sql
import generated/sql/server/teams_sql
import gleam/list
import gleam/option.{type Option, None, Some}
import shared/domain.{
  type AdminGame, type PublicGame, type Standing, type TeamDetail, AdminGame,
  Final, Live, PublicGame, Scheduled, Standing, Team, TeamDetail,
}
import sqlight

pub type QueryError {
  Database(sqlight.Error)
  NotFound(String)
  Validation(String)
  UnexpectedRows(String)
}

pub fn public_games(
  db db: sqlight.Connection,
  team_filter team_filter: Option(String),
) -> Result(List(PublicGame), QueryError) {
  let filter = option.unwrap(team_filter, "")
  case games_sql.list_public_games(db:, param: filter) {
    Ok(rows) -> Ok(list.map(rows, public_game_from_list_row))
    Error(err) -> Error(Database(err))
  }
}

pub fn public_game(
  db db: sqlight.Connection,
  id id: Int,
) -> Result(PublicGame, QueryError) {
  case games_sql.get_game(db:, id:) {
    Ok([row]) -> Ok(public_game_from_get_row(row))
    Ok([]) -> Error(NotFound("game not found"))
    Ok(_) -> Error(UnexpectedRows("expected one game"))
    Error(err) -> Error(Database(err))
  }
}

pub fn standings(db db: sqlight.Connection) -> Result(List(Standing), QueryError) {
  case standings_sql.list_standings(db:) {
    Ok(rows) -> Ok(list.map(rows, fn(row) {
      Standing(
        team_code: option.unwrap(row.team_code, ""),
        team_name: row.team_name,
        slug: row.slug,
        wins: row.wins,
        losses: row.losses,
        points_for: row.points_for,
        points_against: row.points_against,
      )
    }))
    Error(err) -> Error(Database(err))
  }
}

pub fn team_detail(
  db db: sqlight.Connection,
  slug slug: String,
) -> Result(TeamDetail, QueryError) {
  case teams_sql.get_team_by_slug(db:, slug:) {
    Ok([row]) -> {
      let code = option.unwrap(row.code, "")
      let recent = case public_games(db:, team_filter: Some(code)) {
        Ok(games) -> games
        Error(_) -> []
      }
      Ok(TeamDetail(
        code:,
        name: row.name,
        slug: row.slug,
        wins: row.wins,
        losses: row.losses,
        points_for: row.points_for,
        points_against: row.points_against,
        recent_games: recent,
      ))
    }
    Ok([]) -> Error(NotFound("team not found"))
    Ok(_) -> Error(UnexpectedRows("expected one team"))
    Error(err) -> Error(Database(err))
  }
}

pub fn admin_games(db db: sqlight.Connection) -> Result(List(AdminGame), QueryError) {
  case games_sql.list_admin_games(db:) {
    Ok(rows) -> Ok(list.map(rows, admin_game_from_row))
    Error(err) -> Error(Database(err))
  }
}

pub fn create_game(
  db db: sqlight.Connection,
  home_code home_code: String,
  away_code away_code: String,
) -> Result(AdminGame, QueryError) {
  case home_code == "" || away_code == "" {
    True -> Error(Validation("home and away teams are required"))
    False ->
      case home_code == away_code {
        True -> Error(Validation("home and away teams must differ"))
        False ->
          case games_sql.create_game(db:, param: home_code, param_2: away_code) {
            Ok([row]) -> Ok(admin_game_from_create(row))
            Ok([]) -> Error(NotFound("game not created"))
            Ok(_) -> Error(UnexpectedRows("expected one created game"))
            Error(err) -> Error(Database(err))
          }
      }
  }
}

pub fn update_score(
  db db: sqlight.Connection,
  id id: Int,
  home_score home_score: Int,
  away_score away_score: Int,
  period period: String,
) -> Result(AdminGame, QueryError) {
  case
    games_sql.update_game_score(
      db:,
      home_score:,
      away_score:,
      period:,
      id:,
    )
  {
    Ok([row]) -> Ok(admin_game_from_update(row))
    Ok([]) -> Error(NotFound("game not found"))
    Ok(_) -> Error(UnexpectedRows("expected one updated game"))
    Error(err) -> Error(Database(err))
  }
}

pub fn mark_final(
  db db: sqlight.Connection,
  id id: Int,
) -> Result(AdminGame, QueryError) {
  case games_sql.update_game_final(db:, id:) {
    Ok([row]) -> Ok(admin_game_from_final(row))
    Ok([]) -> Error(NotFound("game not found"))
    Ok(_) -> Error(UnexpectedRows("expected one finalized game"))
    Error(err) -> Error(Database(err))
  }
}

pub fn error_message(error: QueryError) -> String {
  case error {
    Database(_) -> "database error"
    NotFound(message) | Validation(message) | UnexpectedRows(message) -> message
  }
}

fn public_game_from_list_row(row: games_sql.ListPublicGamesRow) -> PublicGame {
  PublicGame(
    id: row.id,
    home: Team(code: row.home_code, name: row.home_name, slug: row.home_slug),
    away: Team(code: row.away_code, name: row.away_name, slug: row.away_slug),
    home_score: row.home_score,
    away_score: row.away_score,
    status: game_status(row.final, row.period),
  )
}

fn public_game_from_get_row(row: games_sql.GetGameRow) -> PublicGame {
  PublicGame(
    id: row.id,
    home: Team(code: row.home_code, name: row.home_name, slug: row.home_slug),
    away: Team(code: row.away_code, name: row.away_name, slug: row.away_slug),
    home_score: row.home_score,
    away_score: row.away_score,
    status: game_status(row.final, row.period),
  )
}

fn admin_game_from_row(row: games_sql.ListAdminGamesRow) -> AdminGame {
  AdminGame(
    id: row.id,
    home_code: row.home_code,
    away_code: row.away_code,
    home_score: row.home_score,
    away_score: row.away_score,
    period: row.period,
    status: game_status(row.final, row.period),
  )
}

fn admin_game_from_create(row: games_sql.CreateGameRow) -> AdminGame {
  AdminGame(
    id: row.id,
    home_code: row.home_code,
    away_code: row.away_code,
    home_score: row.home_score,
    away_score: row.away_score,
    period: row.period,
    status: game_status(row.final, row.period),
  )
}

fn admin_game_from_update(row: games_sql.UpdateGameScoreRow) -> AdminGame {
  AdminGame(
    id: row.id,
    home_code: row.home_code,
    away_code: row.away_code,
    home_score: row.home_score,
    away_score: row.away_score,
    period: row.period,
    status: game_status(row.final, row.period),
  )
}

fn admin_game_from_final(row: games_sql.UpdateGameFinalRow) -> AdminGame {
  AdminGame(
    id: row.id,
    home_code: row.home_code,
    away_code: row.away_code,
    home_score: row.home_score,
    away_score: row.away_score,
    period: row.period,
    status: game_status(row.final, row.period),
  )
}

fn game_status(final: Int, period: String) -> shared/domain.GameStatus {
  case final == 1, period {
    True, _ -> Final
    False, "Scheduled" -> Scheduled
    False, _ -> Live(period)
  }
}
