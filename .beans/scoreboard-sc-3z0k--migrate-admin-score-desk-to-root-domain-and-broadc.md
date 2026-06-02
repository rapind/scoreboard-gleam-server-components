---
# scoreboard-sc-3z0k
title: Migrate admin score desk to root domain and broadcast mapper
status: todo
type: task
priority: normal
tags:
    - admin
    - domain
    - broadcast
    - refactor
created_at: 2026-06-02T18:02:21Z
updated_at: 2026-06-02T18:02:21Z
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

- [ ] Admin score desk uses root `AdminGame` and `TeamInfo` types for loaded data and mutation results.
- [ ] Admin page messages remain page-local: score submitted, score updated, final submitted, finalized, failures, and dismiss error.
- [ ] Admin broadcast fanout publishes `GameUpdated(GameSnapshot)` through `server/broadcast.gleam`.
- [ ] Mapping from admin game plus team lookup to public game snapshot is app-owned and tested or covered by focused guard checks.
- [ ] No admin-only row shape leaks into public page render code.

## Validation

- [ ] Run `rg "pub type (AdminGame|TeamInfo|LiveGame)" server/src/server/admin server/src/server/broadcast.gleam` and explain any remaining page-local types.
- [ ] Run admin mutation tests or browser smoke tests if present.
- [ ] Run `gleam format` and `gleam check` in the relevant package.

## Blocked by

- scoreboard-sc-7p6j
- scoreboard-sc-jh2v
