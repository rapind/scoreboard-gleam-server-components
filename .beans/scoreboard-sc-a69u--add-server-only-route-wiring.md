---
# scoreboard-sc-a69u
title: Add server-only route wiring
status: todo
type: task
priority: high
created_at: 2026-05-29T08:30:15Z
updated_at: 2026-05-29T08:30:15Z
parent: scoreboard-sc-uw0g
---

## Goal

Add the server-only route model and route wiring for the Public and Admin Mounts.

## Scope

- Add route model modules under `server/src/generated/routes/public.gleam` and `server/src/generated/routes/admin.gleam` or the nearest documented path.
- Public routes: `/` and `/games` for games list, `/games/:id`, `/standings`, `/teams/:slug`, sign-in routes as needed, and not found.
- Admin routes: `/admin` and `/admin/games`, plus not found.
- Parse direct HTTP request paths and the server component `path` attribute into typed server-only route values.
- Include query handling only where the baseline needs it.
- Do not import route models from `shared` and do not expose route types to `client`.

## Acceptance criteria

- [ ] Public and Admin typed routes live in the Server target only.
- [ ] Dynamic segment files and route names follow the documented page convention (`id_`, `slug_`).
- [ ] Direct URL requests and `path` attribute changes use the same server route parser.
- [ ] Client target still navigates with strings only.
- [ ] Route parsing has behavior-focused tests.
- [ ] `gleam check` passes in `server`.

## Testing expectations

Use red/green tests for route parsing before implementation. Cover:

- `/` and `/games` resolve to the public games route
- `/games/:id`, `/standings`, and `/teams/:slug` parse correctly
- `/admin` and `/admin/games` resolve to the admin games route
- unknown routes become not found
- percent-decoded dynamic segments are handled where routes need them
- client target has no route model import

Use direct assertions for typed route values. Add Birdie snapshots only if the task introduces stable route debug/rendered output where the shape matters.

## References

- `docs/adr/0002-keep-route-models-server-only.md`
- `docs/adr/0014-allow-generated-style-route-wiring-only.md`
- `../scoreboard/shared/src/generated/public/route.gleam` and `../scoreboard/server/src/generated/public/router.gleam` for route coverage only.
