---
# scoreboard-sc-96wz
title: Implement public Mount and pages
status: todo
type: task
priority: high
created_at: 2026-05-29T08:30:39Z
updated_at: 2026-05-29T08:31:58Z
parent: scoreboard-sc-uw0g
---

## Goal

Implement the Public Mount as one Lustre server component with server-owned page modules.

## Scope

- Replace the minimal Public Mount placeholder from the transport bean with the real Public Mount component. Do not create a second parallel Mount module.
- Add server page modules:
  - `server/src/server/public/pages/games.gleam`
  - `server/src/server/public/pages/games/id_.gleam`
  - `server/src/server/public/pages/standings.gleam`
  - `server/src/server/public/pages/teams/slug_.gleam`
- Each page owns page model, page message, loading, update, view, `subscriptions`, and `handle_broadcast` stubs where needed.
- Load data through Marmot-generated SQL modules in `server/src/generated/sql/server`.
- Keep page-shaped data local to pages.
- Render enough HTML to match the generated app's public behavior: games list, game detail, standings, team page, and not found.
- The Public Mount holds one current page and delegates to the active page.
- The Public Mount must expose a `lustre.App` used by the existing transport route.
- The Public Mount must handle `path` attribute updates through Lustre server component attribute decoding, parse the path with `server/src/generated/routes/public.gleam`, load route data, and replace the current page.
- Delete temporary placeholder tests that only asserted placeholder render text once real page coverage exists.

## Acceptance criteria

- [ ] `/` and `/games` render the games list.
- [ ] `/games/:id` renders a game detail page or page-local not-found/error state.
- [ ] `/standings` renders standings.
- [ ] `/teams/:slug` renders team detail with recent games.
- [ ] Page views live inside server page modules, not `shared`.
- [ ] Public Mount handles `path` attribute changes by loading and rendering the new route.
- [ ] Public WebSocket initial render uses the path from the transport query and renders the matching page without a second data request.
- [ ] The existing Public transport route uses the real Public Mount app.
- [ ] Public Mount and page behavior has route-by-route test coverage.
- [ ] `gleam check` passes in `server`.
- [ ] `glinter` passes with no temporary unused-code exceptions.

## Testing expectations

Use red/green tracer bullets route by route. Cover:

- initial `/` or `/games` render includes seeded games
- `/games/:id` renders the selected game and returns a page-local error for a missing game
- `/standings` renders seeded standings
- `/teams/:slug` renders team detail and recent games
- changing the `path` attribute loads a new current page rather than preserving inactive page state
- WebSocket initial mount for at least one public route renders route data from the path query
- temporary placeholder text is gone from public behavior

Tests should exercise public page or Mount interfaces, not private helpers.

Use `server/test/support/test_db.gleam` for SQLite-backed tests so each test gets an isolated in-memory clone of the seeded database.

Use Birdie snapshots for rendered page HTML where the markup shape is the behavior under review. Keep data-loading assertions direct when direct values are clearer.

## References

- `docs/lustre-server-components-for-agents.md`
- `docs/adr/0007-use-current-page-models-inside-mount-runtimes.md`
- `docs/adr/0008-keep-mount-component-model-update-view-together.md`
- `docs/adr/0009-use-server-tea-for-mount-ui.md`
- `../scoreboard/server/src/server/public/pages/*` and `../scoreboard/shared/src/shared/public/pages/*` as behavior/view references only.
