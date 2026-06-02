---
# scoreboard-sc-3z0k
title: Migrate admin score desk to root domain and broadcast mapper
status: completed
type: task
priority: normal
tags:
    - admin
    - domain
    - broadcast
    - refactor
created_at: 2026-06-02T18:02:21Z
updated_at: 2026-06-02T18:41:40Z
parent: scoreboard-sc-har6
blocked_by:
    - scoreboard-sc-7p6j
    - scoreboard-sc-jh2v
---

## Parent

scoreboard-sc-har6

## What to build

Update the admin server-component score desk so shared admin game and team identity data comes from root domain types. The page should still own score submission messages, validation, loading state, failures, and inline error state.

Admin mutation fanout should publish the root game snapshot broadcast using a mapper that combines the updated admin game with team metadata.

## Acceptance criteria

- [x] Admin score desk uses root `AdminGame` and `TeamInfo` types for loaded data and mutation results.
- [x] Admin page messages remain page-local: score submitted, score updated, final submitted, finalized, failures, and dismiss error.
- [x] Admin broadcast fanout publishes `GameUpdated(GameSnapshot)` through `server/broadcast.gleam`.
- [x] Mapping from admin game plus team lookup to public game snapshot is app-owned and tested or covered by focused guard checks.
- [x] No admin-only row shape leaks into public page render code.

## Validation

- [x] Run `rg "pub type (AdminGame|TeamInfo|LiveGame)" server/src/server/admin server/src/server/broadcast.gleam` and explain any remaining page-local types.
- [x] Run admin mutation tests or browser smoke tests if present.
- [x] Run `gleam format` and `gleam check` in the relevant package.

## Blocked by

- scoreboard-sc-7p6j
- scoreboard-sc-jh2v

## Summary of Changes

Migrated the admin score desk to root `AdminGame` and `TeamInfo` domain types. Kept admin page messages local, updated admin rendering to use `GameStatus`, and kept the admin-to-public broadcast mapper app-owned. Guard searches found no remaining page-local admin domain declarations and no admin domain references in public page code. `gleam test` passed with 130 tests.
