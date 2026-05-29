---
# scoreboard-sc-w2av
title: Add database setup workflow
status: todo
type: task
priority: high
created_at: 2026-05-29T08:31:51Z
updated_at: 2026-05-29T08:31:51Z
parent: scoreboard-sc-uw0g
---

## Goal

Make the baseline runnable from source without committing runtime SQLite database files.

## Scope

- Use Marmot's built-in `reset` command for creating `server/db/scoreboard.db` from checked-in migrations and seeds.
- Do not add a repo-owned migration or seed runner.
- Keep runtime database files ignored by git.
- Preserve the existing Marmot SQL source layout under `server/src/server/sql` and generated output under `server/src/generated/sql`.
- Document the database setup command in README.
- If Marmot generation needs to be refreshed, document the command and ensure generated SQL modules remain checked in.

## Acceptance criteria

- [ ] A fresh clone can create `server/db/scoreboard.db` from checked-in files.
- [ ] Migrations and seeds are applied in deterministic order.
- [ ] Runtime DB files remain untracked and ignored.
- [ ] README includes database setup and Marmot refresh notes.
- [ ] Marmot reset smoke verification proves the checked-in migrations and seeds create the expected data.
- [ ] `gleam check` passes in `server` after setup.

## Testing expectations

Do not test Marmot internals. This bean delegates setup behavior to Marmot, so command smoke verification is the right boundary:

- `gleam run -m marmot reset` succeeds from `server/`
- the resulting database contains the expected users, teams, and games
- runtime database files remain ignored

## References

- `server/db/migrations/*`
- `server/db/seeds/*`
- `server/src/server/sql/*`
- `server/src/generated/sql/server/*`
- `server/gleam.toml` Marmot configuration
