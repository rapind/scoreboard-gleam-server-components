---
# scoreboard-sc-hv0t
title: Wire Lustre server component transport
status: todo
type: task
priority: high
created_at: 2026-05-29T08:30:25Z
updated_at: 2026-05-29T08:30:25Z
parent: scoreboard-sc-uw0g
---

## Goal

Wire the browser WebSocket transport for Lustre server components while staying on Lustre's server component path.

## Scope

- Add a small transport module that starts one Lustre server component runtime per WebSocket connection.
- Register the runtime subject with Lustre server component APIs and forward browser runtime messages to the component.
- Send server component client messages back over the WebSocket.
- Pass initial route/path data to the component through start args or constructor arguments, following Lustre examples where possible.
- Do not add an app-owned message protocol, JSON codec, or request/response dispatch layer.

## Acceptance criteria

- [ ] Public and Admin WebSocket endpoints can start their respective Mount component runtimes.
- [ ] Each WebSocket connection gets its own component runtime.
- [ ] Initial path is available to the Mount before first render.
- [ ] The transport is generic Lustre server component plumbing, not a Scoreboard protocol.
- [ ] Transport behavior has test or smoke coverage at the strongest practical boundary.
- [ ] `gleam check` passes in `server`.

## Testing expectations

Prefer behavior tests around any pure transport helpers first. Add smoke coverage for the WebSocket path if practical in this bean. Cover:

- a WebSocket connection starts a new component runtime
- the initial path is passed to the Mount before the first render
- browser runtime messages are forwarded to Lustre without a Scoreboard protocol layer

Do not write fake tests that only assert private function calls. If full WebSocket smoke coverage needs the page Mount from a later bean, state that and add a focused test for the boundary this bean owns.

## References

- `docs/adr/0001-use-lustre-server-components-per-mount.md`
- `docs/adr/0003-use-one-component-runtime-per-websocket-connection.md`
- `docs/adr/0002-keep-route-models-server-only.md`
- https://hexdocs.pm/lustre/lustre/server_component.html
