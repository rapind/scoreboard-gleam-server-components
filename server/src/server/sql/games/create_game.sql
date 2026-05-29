INSERT INTO games (home_code, away_code)
VALUES (?1, ?2)
RETURNING id, home_code, away_code, home_score, away_score, period, final;
