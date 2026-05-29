---
# scoreboard-sc-ng6a
title: Implement admin Mount and score desk
status: todo
type: task
priority: high
created_at: 2026-05-29T08:31:04Z
updated_at: 2026-05-29T08:31:58Z
parent: scoreboard-sc-uw0g
blocked_by:
    - scoreboard-sc-7x1j
---

## Goal

Implement the Admin Mount as one Lustre server component with a server-owned games page and server-side mutations.

## Scope

- Replace the minimal Admin Mount placeholder from the transport bean with the real Admin Mount component. Do not create a second parallel Mount module.
- Add `server/src/server/admin/pages/games.gleam`.
- Page owns model, message, loading, update, view, `subscriptions`, and `handle_broadcast`.
- Load admin games from Marmot-generated SQL.
- Implement admin mutations as server component messages:
  - create game
  - update score/period
  - mark final
  - correct final result if the UI supports it
- Database writes should run through Lustre effects or the nearest idiomatic Lustre server-component effect shape.
- Local validation/errors remain mutation results for the initiating runtime.
- Do not use HTTP form actions for score desk mutations.
- The Admin Mount must expose a `lustre.App` used by the existing authorized Admin transport route.
- Delete temporary placeholder tests that only asserted placeholder render text once real admin page coverage exists.

## Acceptance criteria

- [ ] Authorized `/admin` and `/admin/games` render the score desk through the Admin Mount.
- [ ] Admin game creation writes to SQLite and updates the initiating runtime.
- [ ] Admin score/finalization actions write to SQLite and update the initiating runtime.
- [ ] Validation errors remain local to the initiating Admin runtime.
- [ ] Admin page data and messages are local to `server/src/server/admin/pages/games.gleam`.
- [ ] Admin score-desk behavior has mutation test coverage.
- [ ] `gleam check` passes in `server`.
- [ ] `glinter` passes with no temporary unused-code exceptions.

## Testing expectations

Use red/green tests for admin mutations. Cover:

- authorized admin page loads seeded admin games
- create game persists a row and updates the initiating page model
- updating score/period persists changes and updates the initiating page model
- marking final persists final state
- invalid create or score input produces a local mutation result and does not broadcast as a live update
- authorized Admin WebSocket initial mount renders the real score desk, not placeholder text

Tests should exercise the page or Mount update boundary where possible. Database assertions are acceptable for mutation persistence because SQLite is the real boundary.

Use `server/test/support/test_db.gleam` for mutation tests so each test gets an isolated in-memory clone of the seeded database.

Use Birdie snapshots for stable admin score-desk HTML. Assert mutation results and database persistence directly.

## References

- `docs/lustre-server-components-for-agents.md`
- `docs/adr/0005-handle-admin-mutations-inside-the-admin-server-component.md`
- `docs/adr/0012-use-lustre-effects-for-server-side-work.md`
- `docs/adr/0008-keep-mount-component-model-update-view-together.md`
- `../scoreboard/server/src/server/admin/pages/games.gleam` and `../scoreboard/shared/src/shared/admin/pages/games.gleam` as behavior/view references only.
