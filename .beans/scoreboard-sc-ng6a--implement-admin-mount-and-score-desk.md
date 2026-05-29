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
    - scoreboard-sc-hv0t
    - scoreboard-sc-7x1j
    - scoreboard-sc-w2av
---

## Goal

Implement the Admin Mount as one Lustre server component with a server-owned games page and server-side mutations.

## Scope

- Add `server/src/server/admin_component.gleam` or equivalent Mount component module.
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

## Acceptance criteria

- [ ] Authorized `/admin` and `/admin/games` render the score desk through the Admin Mount.
- [ ] Admin game creation writes to SQLite and updates the initiating runtime.
- [ ] Admin score/finalization actions write to SQLite and update the initiating runtime.
- [ ] Validation errors remain local to the initiating Admin runtime.
- [ ] Admin page data and messages are local to `server/src/server/admin/pages/games.gleam`.
- [ ] `gleam check` passes in `server`.

## References

- `docs/adr/0005-handle-admin-mutations-inside-the-admin-server-component.md`
- `docs/adr/0012-use-lustre-effects-for-server-side-work.md`
- `docs/adr/0008-keep-mount-component-model-update-view-together.md`
- `../scoreboard/server/src/server/admin/pages/games.gleam` and `../scoreboard/shared/src/shared/admin/pages/games.gleam` as behavior/view references only.
