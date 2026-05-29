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

- Add a repeatable command or script for creating `server/db/scoreboard.db` from checked-in migrations and seeds.
- Keep runtime database files ignored by git.
- Preserve the existing Marmot SQL source layout under `server/src/server/sql` and generated output under `server/src/generated/sql`.
- Document the database setup command in README.
- If Marmot generation needs to be refreshed, document the command and ensure generated SQL modules remain checked in.

## Acceptance criteria

- [ ] A fresh clone can create `server/db/scoreboard.db` from checked-in files.
- [ ] Migrations and seeds are applied in deterministic order.
- [ ] Runtime DB files remain untracked and ignored.
- [ ] README includes database setup and Marmot refresh notes.
- [ ] Test coverage verifies successful setup behavior and at least one failure path.
- [ ] `gleam check` passes in `server` after setup.

## Testing expectations

Add tests around the setup workflow's public/testable boundary. Cover:

- fresh setup creates the expected users, teams, and games
- migrations run before seeds in filename order
- a missing directory, unreadable file, or SQL execution failure returns a failure instead of printing success

Use a red/green loop for the failure behavior if the current script still swallows errors.

## References

- `server/db/migrations/*`
- `server/db/seeds/*`
- `server/src/server/sql/*`
- `server/src/generated/sql/server/*`
- `server/gleam.toml` Marmot configuration
