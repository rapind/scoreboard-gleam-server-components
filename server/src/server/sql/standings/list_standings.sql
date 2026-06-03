SELECT
  teams.code AS team_code,
  teams.name AS team_name,
  teams.slug,
  COALESCE(SUM(CASE
    WHEN games.final = 1 AND games.home_code = teams.code AND games.home_score > games.away_score THEN 1
    WHEN games.final = 1 AND games.away_code = teams.code AND games.away_score > games.home_score THEN 1
    ELSE 0
  END), 0) AS wins,
  COALESCE(SUM(CASE
    WHEN games.final = 1 AND games.home_code = teams.code AND games.home_score < games.away_score THEN 1
    WHEN games.final = 1 AND games.away_code = teams.code AND games.away_score < games.home_score THEN 1
    ELSE 0
  END), 0) AS losses,
  COALESCE(SUM(CASE
    WHEN games.final = 1 AND games.home_code = teams.code THEN games.home_score
    WHEN games.final = 1 AND games.away_code = teams.code THEN games.away_score
    ELSE 0
  END), 0) AS points_for,
  COALESCE(SUM(CASE
    WHEN games.final = 1 AND games.home_code = teams.code THEN games.away_score
    WHEN games.final = 1 AND games.away_code = teams.code THEN games.home_score
    ELSE 0
  END), 0) AS points_against
FROM teams
LEFT JOIN games ON games.home_code = teams.code OR games.away_code = teams.code
GROUP BY teams.code, teams.name, teams.slug
ORDER BY wins DESC, losses ASC, points_for DESC, teams.code ASC;
