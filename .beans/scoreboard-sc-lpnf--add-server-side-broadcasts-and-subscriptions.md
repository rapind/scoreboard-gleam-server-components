---
# scoreboard-sc-lpnf
title: Add server-side broadcasts and subscriptions
status: todo
type: task
priority: high
created_at: 2026-05-29T08:31:16Z
updated_at: 2026-05-29T08:31:16Z
parent: scoreboard-sc-uw0g
blocked_by:
    - scoreboard-sc-96wz
    - scoreboard-sc-ng6a
---

## Goal

Add the server-only live-update contract and server-side pubsub path for game changes.

## Scope

- Add server-only `Broadcast` and `BroadcastSubscription` types.
- Broadcast constructors:
  - `GameUpdated(game: LiveGame)`
  - `GameCreated(game: LiveGame)`
- Subscription constructors should stay small:
  - exact game id
  - team involvement
  - finalized games
  - all games
- Define `LiveGame` as the canonical server-only payload carried by game broadcasts.
- Use Lustre `server_component.select` and the publish-subscribe example shape rather than a custom client protocol.
- Page modules expose subscriptions with a plain page-level function.
- Mount components subscribe based on the current page and route broadcasts to the current page's `handle_broadcast`.
- Admin mutations publish broadcasts only after committed data changes.
- Use `server_component.select` from inside the Mount component runtime. Do not create a custom browser protocol, a global client socket, or client-visible broadcast payloads.
- Broadcast delivery must update only the current page model for that runtime.
- Validation errors, attempted actions, and form-local states must not publish broadcasts.

## Acceptance criteria

- [ ] Broadcast payloads are server-only and never exposed as client protocol messages.
- [ ] Public games list receives all game updates/creates.
- [ ] Public game detail receives updates for its game.
- [ ] Public team page receives updates/creates involving that team.
- [ ] Public standings derives from finalized game updates, with no separate `StandingsUpdated` event.
- [ ] Admin games page receives relevant game updates/creates.
- [ ] Duplicate/self broadcasts are harmless because payloads are state replacement, not deltas.
- [ ] Broadcast matching and page handling has test coverage.
- [ ] `gleam check` passes in `server`.
- [ ] `glinter` passes with no temporary unused-code exceptions.
- [ ] Architecture guard confirms no `StandingsUpdated`, `ToServer`, `ToClient`, or broadcast client protocol was introduced.

## Testing expectations

Use red/green tests for the pure broadcast matching rules first. Cover:

- exact game subscription receives matching game updates
- team subscription receives updates and creates involving that team
- finalized-games subscription receives only finalized game updates
- all-games subscription receives updates and creates
- duplicate broadcasts are state replacement and do not double-apply score deltas
- standings derives from finalized `GameUpdated` and no `StandingsUpdated` type exists
- broadcasts from admin mutations are sent only after the database write succeeds
- invalid admin mutations do not publish broadcasts

Add integration or smoke coverage for `server_component.select` delivery if practical in this bean. If not practical, state why and leave that behavior for the end-to-end smoke bean.

## References

- `docs/lustre-server-components-for-agents.md`
- `docs/adr/0006-use-server-side-pubsub-for-live-public-updates.md`
- `docs/adr/0012-use-lustre-effects-for-server-side-work.md`
- Lustre publish-subscribe example: https://github.com/lustre-labs/lustre/tree/main/examples/06-server-components/05-publish-subscribe
