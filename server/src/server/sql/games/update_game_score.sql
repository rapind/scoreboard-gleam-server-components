UPDATE games
SET home_score = ?1,
    away_score = ?2,
    period = ?3,
    final = 0
WHERE id = ?4
RETURNING id, home_code, away_code, home_score, away_score, period, final;
