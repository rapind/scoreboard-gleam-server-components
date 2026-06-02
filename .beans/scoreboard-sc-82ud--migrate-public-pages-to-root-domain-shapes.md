---
# scoreboard-sc-82ud
title: Migrate public pages to root domain shapes
status: completed
type: task
priority: normal
tags:
    - public
    - domain
    - refactor
created_at: 2026-06-02T18:02:21Z
updated_at: 2026-06-02T18:38:23Z
parent: scoreboard-sc-har6
blocked_by:
    - scoreboard-sc-7p6j
    - scoreboard-sc-jh2v
---

## Parent

scoreboard-sc-har6

## What to build

Update the public server-component pages so their loaded data uses root domain types. The pages should still own local `Model`, `Message`, loading state, not-found state, failures, and rendering.

This covers home, games list, game detail, standings, and team detail. Page-specific aliases are fine only when they name a real UI concern rather than duplicating shared scoreboard data.

## Acceptance criteria

- [x] Public games and home use `PublicGameSummary` from the root domain.
- [x] Public game detail uses `GameDetail` from the root domain and patches from `GameSnapshot` broadcasts.
- [x] Public standings uses `StandingRow` from the root domain.
- [x] Public team detail uses `TeamDetail` and root game summary/snapshot data rather than a local `TeamGame` clone.
- [x] Public page `Model` and `Message` types remain local to their page modules.
- [x] Render code uses domain helpers or small local view helpers, not duplicate domain constructors.

## Validation

- [x] Run `rg "pub type (GameSummary|TeamGame|GameDetail|TeamDetail|StandingRow)" server/src/server/public` and explain any remaining page-local types.
- [x] Run `gleam format` and `gleam check` in the relevant package.
- [x] Run existing SSR/browser tests that cover public pages.

## Blocked by

- scoreboard-sc-7p6j
- scoreboard-sc-jh2v

## Summary of Changes

Migrated public games, game detail, standings, and team detail pages to root Server domain types. The team page now carries `TeamDetail(recent_games:)` rather than a separate page-local game list. Updated public page tests and broadcast tests for the new public domain shapes. The duplicate public type guard has no remaining hits, and `gleam test` passed with 130 tests.
