UPDATE games
SET final = 1,
    period = 'Final'
WHERE id = ?1
RETURNING id, home_code, away_code, home_score, away_score, period, final;
