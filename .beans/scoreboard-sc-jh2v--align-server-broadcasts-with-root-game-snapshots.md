---
# scoreboard-sc-jh2v
title: Align server broadcasts with root game snapshots
status: todo
type: task
priority: high
tags:
    - broadcast
    - refactor
created_at: 2026-06-02T18:01:59Z
updated_at: 2026-06-02T18:01:59Z
parent: scoreboard-sc-har6
blocked_by:
    - scoreboard-sc-7p6j
---

## Parent

scoreboard-sc-har6

## What to build

Change the server-component broadcast contract to use the root game snapshot domain type instead of owning a separate live game payload. Broadcasts stay server-side and remain the app-level event contract for server-component runtimes.

The result should read as the server-component counterpart to unified's `GameUpdated(GameSnapshot)`, without adding `ToClient`.

## Acceptance criteria

- [ ] `server/broadcast.gleam` uses the root `GameSnapshot` type for `GameUpdated`.
- [ ] Broadcast subscription matching reads team ids, slugs, and final status from the root game snapshot shape.
- [ ] Existing subscription concepts remain intact: exact game, team involved, team slug, finalized games, and all games.
- [ ] Broadcast registry mechanics remain server-side and do not leak a client wire payload.
- [ ] Page code no longer imports or constructs a separate `LiveGame` type.

## Validation

- [ ] Run `rg "LiveGame" server/src` and confirm there are no remaining references.
- [ ] Run broadcast-related unit or smoke tests if present.
- [ ] Run `gleam format` and `gleam check` in the relevant package.

## Blocked by

scoreboard-sc-7p6j
