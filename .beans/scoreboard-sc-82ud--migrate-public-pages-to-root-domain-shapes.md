---
# scoreboard-sc-82ud
title: Migrate public pages to root domain shapes
status: todo
type: task
priority: normal
tags:
    - public
    - domain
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

Update the public server-component pages so their loaded data uses root domain types. The pages should still own local `Model`, `Message`, loading state, not-found state, failures, and rendering.

This covers home, games list, game detail, standings, and team detail. Page-specific aliases are fine only when they name a real UI concern rather than duplicating shared scoreboard data.

## Acceptance criteria

- [ ] Public games and home use `PublicGameSummary` from the root domain.
- [ ] Public game detail uses `GameDetail` from the root domain and patches from `GameSnapshot` broadcasts.
- [ ] Public standings uses `StandingRow` from the root domain.
- [ ] Public team detail uses `TeamDetail` and root game summary/snapshot data rather than a local `TeamGame` clone.
- [ ] Public page `Model` and `Message` types remain local to their page modules.
- [ ] Render code uses domain helpers or small local view helpers, not duplicate domain constructors.

## Validation

- [ ] Run `rg "pub type (GameSummary|TeamGame|GameDetail|TeamDetail|StandingRow)" server/src/server/public` and explain any remaining page-local types.
- [ ] Run `gleam format` and `gleam check` in the relevant package.
- [ ] Run existing SSR/browser tests that cover public pages.

## Blocked by

- scoreboard-sc-7p6j
- scoreboard-sc-jh2v
