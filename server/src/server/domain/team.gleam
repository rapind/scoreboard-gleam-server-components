//// Shared scoreboard team domain types.

import server/domain/game.{type PublicGameSummary}

pub type TeamDetail {
  TeamDetail(
    code: String,
    name: String,
    slug: String,
    wins: Int,
    losses: Int,
    points_for: Int,
    points_against: Int,
    recent_games: List(PublicGameSummary),
  )
}

pub type TeamInfo {
  TeamInfo(code: String, name: String, slug: String)
}
