---
# scoreboard-sc-wndm
title: Add end-to-end smoke coverage
status: todo
type: task
priority: normal
created_at: 2026-05-29T08:31:36Z
updated_at: 2026-05-29T08:31:36Z
parent: scoreboard-sc-uw0g
blocked_by:
    - scoreboard-sc-lpnf
    - scoreboard-sc-xed8
---

## Goal

Add smoke coverage that proves the server-component baseline works end to end and stays aligned with the documented architecture.

## Scope

- Add server tests and/or Node smoke scripts for direct public page loads.
- Cover unauthenticated Admin redirect and authenticated Admin access.
- Cover at least one admin mutation causing another open public runtime to update.
- Cover same-Mount navigation through the `path` attribute if feasible in a smoke test.
- Add architecture guard checks for removed protocol concepts.
- Keep tests focused on the baseline behavior, not generated framework internals.
- Smoke tests must exercise the app through public HTTP/WebSocket/browser behavior. Do not satisfy this bean with direct page helper tests.
- Test setup and cleanup must be reliable on success and failure paths.

## Acceptance criteria

- [ ] Public games, game detail, standings, and team routes have smoke coverage.
- [ ] Admin auth boundary has smoke coverage.
- [ ] Admin score update or game creation produces a visible update in a subscribed public runtime.
- [ ] Same-Mount navigation avoids full reload and updates server-rendered content.
- [ ] Guard check fails if `ToServer`, `ToClient`, generated protocol, codec, or client TEA returns.
- [ ] `gleam format` and `gleam check` pass for all targets.
- [ ] `glinter` passes, except explicitly named generated-code issues.
- [ ] Test command(s) are documented in README or a bean note.
- [ ] Smoke harness shuts down servers, sockets, browser sessions, and temp files on failure as well as success.

## Testing expectations

This bean closes gaps left by earlier beans. It should add end-to-end smoke coverage that exercises the running app through public behavior:

- direct public page loads
- Admin sign-in and authorization boundary
- Admin mutation reflected in a subscribed public runtime
- same-Mount browser navigation through `path` attribute changes
- architecture guard for forbidden protocol/client-TEA concepts

Use red/green where possible for missing smoke behaviors. If an earlier bean already added reliable coverage for a behavior, keep this bean focused on wiring those checks into a repeatable command.

Use Birdie snapshots for stable rendered HTML or command output that is useful to review as a whole. Do not snapshot dynamic runtime values unless they are normalized first.

## References

- `../scoreboard/server/test/*` as test-behavior references only.
- `CONTEXT.md`
- `docs/adr/0006-use-server-side-pubsub-for-live-public-updates.md`
