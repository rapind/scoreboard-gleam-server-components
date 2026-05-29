---
# scoreboard-sc-vlng
title: Create server shell and context
status: completed
type: task
priority: high
created_at: 2026-05-29T08:30:05Z
updated_at: 2026-05-29T10:17:21Z
parent: scoreboard-sc-uw0g
---

## Goal

Create the minimal server foundation for the baseline without bringing back the old copied app architecture.

## Scope

- Add the Erlang server entry point under `server/src/scoreboard_server.gleam`.
- Open the SQLite database from `server/db/scoreboard.db`.
- Serve a basic Mist HTTP app on `PORT` or `8080`.
- Define a server-owned context module for dependencies needed by Mount components, starting with the SQLite connection and the live-update hub placeholder if needed by later tasks.
- Serve the Lustre server component browser runtime script from Lustre's priv directory.
- Keep the server code free of `ToServer`, `ToClient`, generated protocol, codec, and shared target imports.

## Acceptance criteria

- [ ] `server/src/scoreboard_server.gleam` starts a Mist server.
- [ ] Server dependencies are passed through a `ServerContext` value rather than globals.
- [ ] Runtime asset route for Lustre server components is available.
- [ ] `gleam check` passes in `server`.
- [ ] `rg "ToServer|ToClient|codec|protocol|import shared" server/src` finds no app protocol layer.

## References

- `docs/adr/0013-pass-server-context-to-mount-components.md`
- `docs/adr/0010-follow-lustre-defaults-unless-the-target-split-forces-a-boundary.md`
- `../scoreboard/server/src/scoreboard_server.gleam` only as a behavior reference, not as architecture to copy.
