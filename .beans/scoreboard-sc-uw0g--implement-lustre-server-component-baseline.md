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

## Child bean acceptance bar

Every child bean must meet the task it was assigned and compile cleanly. Do not report a bean as done while any of these are true:

- Production routes or modules are still placeholders that do not use the new implementation.
- Public exports exist only for a future bean. Future callers are not an acceptable glinter-ignore reason.
- A test only proves a helper works while the production path remains unwired.
- A test checks removed or old behavior after the replacement behavior is known.
- Test cleanup runs only on the success path.
- A runtime, server, database connection, process, or socket can leak on error, failed startup, failed upgrade, invalid input, or assertion failure.
- The implementation uses Lustre internals when a public Lustre API covers the same behavior.
- ETF, `term_to_binary`, `binary_to_term`, or Erlang term serialization appears anywhere in app or test code.
- The summary names checks that were not actually run.

If a bean needs a temporary placeholder to make the current vertical slice executable, the placeholder must be directly wired through the production path, covered by the current task's tests, and replaced or deleted by the next bean that owns the real behavior. Do not leave duplicate placeholder tests once stronger behavior coverage exists.

Every bean summary must list exact commands run and any intentional exceptions. `glinter` is the last code-quality command. `glinter` exceptions must name the file, rule, and durable reason; temporary unused code is not durable.

Every bean that touches transport, WebSocket tests, FFI, or client-server boundaries must run this guard:

`rg "term_to_binary|binary_to_term|ETF|External Term Format" server/src server/test client shared`

## Primary references

- `CONTEXT.md`
- `docs/lustre-server-components-for-agents.md`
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
- `scoreboard-sc-tdb0` Add cloned SQLite test database support
- `scoreboard-sc-a69u` Add server-only route wiring
- `scoreboard-sc-hv0t` Wire Lustre server component transport

1. `scoreboard-sc-96wz` Implement public Mount and pages
2. `scoreboard-sc-7x1j` Implement sign-in gate and admin authorization
3. `scoreboard-sc-ng6a` Implement admin Mount and score desk
4. `scoreboard-sc-lpnf` Add server-side broadcasts and subscriptions
5. `scoreboard-sc-xed8` Add Modem navigation helper
6. `scoreboard-sc-wndm` Add end-to-end smoke coverage

## Testing approach

Every child bean should add behavior-focused test coverage where practical. Prefer red/green tracer bullets: write one failing test for one behavior, implement the smallest code that passes, then repeat. Do not write broad imagined test suites before implementation.

Use Birdie snapshot tests when output shape is the behavior under review, such as rendered HTML, generated text, or stable route/debug output. Do not snapshot behavior that is better asserted with direct values. Use `gleam run -m birdie accept` when new snapshots have been reviewed and should be accepted without stepping through each one interactively.

When red/green is not reasonable, explain why in the bean summary and add the strongest practical verification instead. Examples: scaffolding-only work, generated-code refreshes, or browser behavior that needs a later smoke test harness.

## Handoff notes for Claude

Start from this epic, then claim the first unblocked child bean. The sibling app at `../scoreboard` is a behavior reference and visual reference only. Do not copy its generated protocol architecture. The baseline is intentionally server-owned: server pages own data, messages, views, route handling, and broadcasts. The client target is only a navigation helper. The shared target should remain unused unless a task creates a real cross-target need.
