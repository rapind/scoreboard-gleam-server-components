---
# scoreboard-sc-7x1j
title: Implement sign-in gate and admin authorization
status: todo
type: task
priority: high
created_at: 2026-05-29T08:30:51Z
updated_at: 2026-05-29T08:30:51Z
parent: scoreboard-sc-uw0g
blocked_by:
    - scoreboard-sc-vlng
    - scoreboard-sc-a69u
---

## Goal

Implement the public sign-in gate and protect the Admin Mount boundary.

## Scope

- Add server-side authentication helpers for the seeded admin user.
- Render the sign-in UI through public server-component-rendered UI.
- Submit credentials through HTTP POST so cookies and redirects stay at the HTTP boundary.
- Redirect unauthenticated `/admin` and `/admin/games` requests to sign-in with `return_to`.
- Reject unauthenticated Admin WebSocket connections before creating an Admin Mount component runtime.
- Keep credential/session handling outside the Admin Mount component itself.

## Acceptance criteria

- [ ] Unauthenticated `/admin` redirects to sign-in with return path.
- [ ] Successful sign-in sets cookies and redirects to the requested admin path.
- [ ] Sign-out clears the admin cookie and returns to public pages.
- [ ] Admin WebSocket endpoint rejects unauthenticated connections before runtime creation.
- [ ] Authorized admin users can reach the Admin Mount.
- [ ] `gleam check` passes in `server`.

## References

- `docs/adr/0004-keep-sign-in-outside-authorized-admin-mount.md`
- `server/db/seeds/001_users.sql`
- `../scoreboard/server/src/server/authentication_context_loader.gleam` and auth files as behavior references only.
