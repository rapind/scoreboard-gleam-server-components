---
# scoreboard-sc-uw0g
title: Implement Lustre server-component baseline
status: todo
type: epic
priority: high
created_at: 2026-05-29T08:29:50Z
updated_at: 2026-05-29T08:32:11Z
---

## What to build

Implement the hand-written Scoreboard baseline using Lustre server components directly. The baseline should match the documented architecture in `CONTEXT.md` and `docs/adr/`:

- one Public Mount at `/`
- one Admin Mount at `/admin`
- one Lustre server component per Mount
- server-owned route models, pages, broadcasts, and page data
- client target as a Modem navigation helper only
- shared target intentionally unused unless a later task creates a real cross-target need
- no `ToServer`, `ToClient`, codecs, generated protocol, client TEA, or app-owned WebSocket protocol

Use `../scoreboard` as a behavior and visual reference when useful, but do not copy the generated protocol architecture.

## Acceptance criteria

- [ ] Public routes render through the Public Mount server component.
- [ ] Admin routes render through the Admin Mount server component only after authorization.
- [ ] Client-side navigation updates the server component `path` attribute instead of reloading same-Mount pages.
- [ ] Admin score changes and game creation run inside the Admin server component and update other subscribed runtimes.
- [ ] Each child bean adds behavior-focused test coverage where practical.
- [ ] `gleam format` and `gleam check` pass for relevant targets.
- [ ] The final implementation still has no `ToServer`, `ToClient`, codec, generated protocol, or client TEA layer.

## Primary references

- `CONTEXT.md`
- `docs/adr/0001-use-lustre-server-components-per-mount.md`
- `docs/adr/0002-keep-route-models-server-only.md`
- `docs/adr/0006-use-server-side-pubsub-for-live-public-updates.md`
- `docs/adr/0008-keep-mount-component-model-update-view-together.md`
- `docs/adr/0011-use-modem-for-browser-navigation.md`
- Lustre server component docs: https://hexdocs.pm/lustre/lustre/server_component.html
- Lustre publish-subscribe example: https://github.com/lustre-labs/lustre/tree/main/examples/06-server-components/05-publish-subscribe


## Implementation order

Completed:

- `scoreboard-sc-vlng` Create server shell and context
- `scoreboard-sc-w2av` Add database setup workflow

1. `scoreboard-sc-a69u` Add server-only route wiring
2. `scoreboard-sc-hv0t` Wire Lustre server component transport
3. `scoreboard-sc-tdb0` Add cloned SQLite test database support
4. `scoreboard-sc-96wz` Implement public Mount and pages
5. `scoreboard-sc-7x1j` Implement sign-in gate and admin authorization
6. `scoreboard-sc-ng6a` Implement admin Mount and score desk
7. `scoreboard-sc-lpnf` Add server-side broadcasts and subscriptions
8. `scoreboard-sc-xed8` Add Modem navigation helper
9. `scoreboard-sc-wndm` Add end-to-end smoke coverage

## Testing approach

Every child bean should add behavior-focused test coverage where practical. Prefer red/green tracer bullets: write one failing test for one behavior, implement the smallest code that passes, then repeat. Do not write broad imagined test suites before implementation.

Use Birdie snapshot tests when output shape is the behavior under review, such as rendered HTML, generated text, or stable route/debug output. Do not snapshot behavior that is better asserted with direct values. Use `gleam run -m birdie accept` when new snapshots have been reviewed and should be accepted without stepping through each one interactively.

When red/green is not reasonable, explain why in the bean summary and add the strongest practical verification instead. Examples: scaffolding-only work, generated-code refreshes, or browser behavior that needs a later smoke test harness.

## Handoff notes for Claude

Start from this epic, then claim the first unblocked child bean. The sibling app at `../scoreboard` is a behavior reference and visual reference only. Do not copy its generated protocol architecture. The baseline is intentionally server-owned: server pages own data, messages, views, route handling, and broadcasts. The client target is only a navigation helper. The shared target should remain unused unless a task creates a real cross-target need.
