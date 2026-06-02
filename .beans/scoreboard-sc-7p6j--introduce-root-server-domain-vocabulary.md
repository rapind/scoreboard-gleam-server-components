---
# scoreboard-sc-7p6j
title: Introduce root server domain vocabulary
status: todo
type: task
priority: high
tags:
    - domain
    - refactor
created_at: 2026-06-02T18:01:40Z
updated_at: 2026-06-02T18:02:47Z
parent: scoreboard-sc-har6
blocked_by:
    - scoreboard-sc-njm2
---

## Parent

scoreboard-sc-har6

## What to build

Add root server domain modules for canonical scoreboard data, matching the sibling unified vocabulary where the concepts line up. The domain modules should be server-component-local architecture, not wire API modules.

Expected concepts include game status, team identity, public game summaries, game detail, game snapshots, admin game data, team detail, team info, and standings rows. Page loading state, form state, inline errors, and page messages stay in page modules.

## Acceptance criteria

- [ ] Root server domain modules exist under `server/src/server/domain/**`.
- [ ] Canonical shared types use names aligned with the unified project where practical: `GameStatus`, `Team`, `PublicGameSummary`, `GameDetail`, `GameSnapshot`, `AdminGame`, `TeamDetail`, `TeamInfo`, and `StandingRow`.
- [ ] Domain modules do not import page modules, generated route modules, Lustre element modules, or server-component runtime modules.
- [ ] Domain helper functions only encode domain decisions or small adaptations such as game status conversion.
- [ ] No `ToServer` or `ToClient` modules or types are added.

## Validation

- [ ] Run `gleam format` in the relevant package.
- [ ] Run `gleam check` in the relevant target.
- [ ] Run `rg "pub type (GameSummary|TeamGame|LiveGame|StandingRow|TeamDetail|AdminGame|TeamInfo)" server/src/server/public server/src/server/admin server/src/server/broadcast.gleam` to find remaining page-owned shared domain shapes.
- [ ] Run `rg "ToServer|ToClient" server/src` and confirm no fake wire protocol was introduced.

## Blocked by

scoreboard-sc-njm2
