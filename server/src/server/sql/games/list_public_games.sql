SELECT
  games.id,
  games.home_code,
  home.name AS home_name,
  home.slug AS home_slug,
  games.away_code,
  away.name AS away_name,
  away.slug AS away_slug,
  games.home_score,
  games.away_score,
  games.period,
  games.final
FROM games
JOIN teams AS home ON home.code = games.home_code
JOIN teams AS away ON away.code = games.away_code
WHERE
  ?1 = ''
  OR games.home_code = ?1
  OR games.away_code = ?1
ORDER BY games.id DESC;
