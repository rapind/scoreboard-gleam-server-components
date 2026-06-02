//// Shared scoreboard game domain types.
////
//// Server-component pages keep local TEA state and messages. Canonical
//// scoreboard data lives here so public pages, admin pages, and broadcasts can
//// use the same names without introducing a browser-visible wire protocol.

pub type GameStatus {
  Scheduled
  Live(period: String)
  Final
}

pub type Team {
  Team(code: String, name: String, slug: String)
}

pub type PublicGameSummary {
  PublicGameSummary(
    id: Int,
    home: Team,
    away: Team,
    home_score: Int,
    away_score: Int,
    status: GameStatus,
  )
}

pub type GameDetail {
  GameDetail(
    id: Int,
    home: Team,
    away: Team,
    home_score: Int,
    away_score: Int,
    status: GameStatus,
    scoring_summary: List(String),
  )
}

pub type GameSnapshot {
  GameSnapshot(
    id: Int,
    home: Team,
    away: Team,
    home_score: Int,
    away_score: Int,
    status: GameStatus,
  )
}

pub type AdminGame {
  AdminGame(
    id: Int,
    home_code: String,
    away_code: String,
    home_score: Int,
    away_score: Int,
    status: GameStatus,
  )
}

pub fn status_from_database(
  period period: String,
  final final: Int,
) -> GameStatus {
  case final == 1, period {
    True, _ -> Final
    False, "" -> Scheduled
    False, _ -> Live(period)
  }
}

pub fn status_period(status: GameStatus) -> String {
  case status {
    Scheduled -> ""
    Live(period) -> period
    Final -> "Final"
  }
}

pub fn status_is_final(status: GameStatus) -> Bool {
  case status {
    Final -> True
    _ -> False
  }
}
