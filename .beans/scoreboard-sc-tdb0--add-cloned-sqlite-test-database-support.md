---
# scoreboard-sc-tdb0
title: Add cloned SQLite test database support
status: todo
type: task
priority: high
created_at: 2026-05-29T00:00:00Z
updated_at: 2026-05-29T00:00:00Z
parent: scoreboard-sc-uw0g
---

## Goal

Give server tests fast, isolated SQLite databases without adding a custom migration or seed runner.

## Scope

- Add `server/test/support/test_db.gleam`.
- Add the Erlang FFI needed to clone an open SQLite database with SQLite's backup API, following `../../curling/v3/src/test_db_ffi.erl`.
- Build one cached template database per test run from Marmot's built-in reset workflow.
- Return a fresh in-memory clone for each test that needs database access.
- Enable SQLite foreign keys on cloned test connections.
- Keep runtime database files ignored by git.
- Do not add `dev/setup_db.gleam` or any repo-owned migration or seed runner.

## Acceptance criteria

- [ ] `test_db.setup()` returns a fresh in-memory SQLite connection per call.
- [ ] The cloned test database contains the checked-in seeded users, teams, and games.
- [ ] Mutating one cloned connection does not affect another cloned connection.
- [ ] Test setup uses Marmot's reset behavior rather than reimplementing migration or seed ordering.
- [ ] Server tests can use `support/test_db` for page, auth, and mutation tests.
- [ ] `gleam check` and `gleam test` pass in `server`.

## Testing expectations

Use red/green tests for the test helper itself. Cover:

- seeded row counts are present in a cloned connection
- two calls to `test_db.setup()` return isolated databases
- foreign key enforcement is enabled on cloned connections

The helper may use a cached template internally, but tests should assert observable behavior, not cache mechanics.

## References

- `docs/adr/0015-use-marmot-reset-and-cloned-sqlite-test-databases.md`
- `../../curling/v3/test/support/test_db.gleam`
- `../../curling/v3/src/test_db_ffi.erl`
- `server/db/migrations/*`
- `server/db/seeds/*`
- `server/gleam.toml` Marmot configuration
