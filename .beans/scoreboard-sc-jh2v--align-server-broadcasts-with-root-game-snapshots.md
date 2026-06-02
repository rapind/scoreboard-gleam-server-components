---
# scoreboard-sc-jh2v
title: Align server broadcasts with root game snapshots
status: completed
type: task
priority: high
tags:
    - broadcast
    - refactor
created_at: 2026-06-02T18:01:59Z
updated_at: 2026-06-02T18:34:08Z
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

- [x] `server/broadcast.gleam` uses the root `GameSnapshot` type for `GameUpdated`.
- [x] Broadcast subscription matching reads team ids, slugs, and final status from the root game snapshot shape.
- [x] Existing subscription concepts remain intact: exact game, team involved, team slug, finalized games, and all games.
- [x] Broadcast registry mechanics remain server-side and do not leak a client wire payload.
- [x] Page code no longer imports or constructs a separate `LiveGame` type.

## Validation

- [x] Run `rg "LiveGame" server/src` and confirm there are no remaining references.
- [x] Run broadcast-related unit or smoke tests if present.
- [x] Run `gleam format` and `gleam check` in the relevant package.

## Blocked by

scoreboard-sc-7p6j

## Summary of Changes

Changed `GameUpdated` to carry the root Server `GameSnapshot` domain type. Updated broadcast matching, public page adapters, admin broadcast fanout, admin page broadcast handling, and broadcast tests to use `GameSnapshot` instead of the removed `LiveGame` type. `gleam test` passed with 130 tests.
