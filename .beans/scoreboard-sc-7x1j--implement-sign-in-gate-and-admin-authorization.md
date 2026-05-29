---
# scoreboard-sc-7x1j
title: Implement sign-in gate and admin authorization
status: todo
type: task
priority: high
created_at: 2026-05-29T08:30:51Z
updated_at: 2026-05-29T08:30:51Z
parent: scoreboard-sc-uw0g
---

## Goal

Implement the public sign-in gate and protect the Admin Mount boundary.

## Scope

- Add server-side authentication helpers for the seeded admin user.
- Render the sign-in UI through public server-component-rendered UI.
- Use a sign-in code flow only; do not add password sign-in routes.
- Submit credentials through HTTP POST so cookies and redirects stay at the HTTP boundary.
- Redirect unauthenticated `/admin` and `/admin/games` requests to sign-in with `return_to`.
- Reject unauthenticated Admin WebSocket connections before creating an Admin Mount component runtime.
- Keep credential/session handling outside the Admin Mount component itself.
- Do not add a long-lived test whose only purpose is to assert an old password route returns 404. Use a source guard if needed to prove password sign-in code was not introduced.
- Authorization must be checked before `transport.ws_handler` or any Admin Mount runtime startup.

## Acceptance criteria

- [ ] Unauthenticated `/admin` redirects to sign-in with return path.
- [ ] Successful sign-in sets cookies and redirects to the requested admin path.
- [ ] Sign-out clears the admin cookie and returns to public pages.
- [ ] Admin WebSocket endpoint rejects unauthenticated connections before runtime creation.
- [ ] Authorized admin users can reach the Admin Mount.
- [ ] Sign-in gate and Admin authorization behavior has test coverage.
- [ ] `gleam check` passes in `server`.
- [ ] `glinter` passes with no temporary unused-code exceptions.

## Testing expectations

Use red/green tests around the HTTP/auth boundary. Cover:

- unauthenticated `/admin` redirects to sign-in with `return_to`
- successful sign-in sets the expected cookies and redirects to `return_to`
- invalid credentials do not grant admin access
- sign-out clears the admin cookie
- unauthenticated Admin WebSocket requests are rejected before runtime creation
- no password sign-in implementation is introduced, checked with a source guard rather than an old-route behavior test

Use `server/test/support/test_db.gleam` for SQLite-backed auth tests so each test gets an isolated in-memory clone of the seeded database.

Tests should verify observable HTTP/auth behavior rather than private cookie parsing details unless a helper is intentionally public.

Use Birdie snapshots only for stable sign-in HTML. Assert redirects, cookies, and authorization results directly.

## References

- `docs/adr/0004-keep-sign-in-outside-authorized-admin-mount.md`
- `server/db/seeds/001_users.sql`
- `../scoreboard/server/src/server/authentication_context_loader.gleam` and auth files as behavior references only.
