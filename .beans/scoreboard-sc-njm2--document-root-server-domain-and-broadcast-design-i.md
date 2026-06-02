---
# scoreboard-sc-njm2
title: Document root server domain and broadcast design in ADRs
status: completed
type: task
priority: high
tags:
    - adr
    - architecture
created_at: 2026-06-02T18:01:40Z
updated_at: 2026-06-02T18:29:51Z
parent: scoreboard-sc-har6
---

## Parent

scoreboard-sc-har6

## What to build

Update the ADRs so the server-component example's intended design is explicit: it mirrors the unified app's root domain modelling and broadcast vocabulary, while still using Lustre server-component page messages instead of `ToServer` and `ToClient`.

The ADR update should describe the current or intended design, not narrate the old implementation. Prefer updating the existing relevant ADRs over adding a new ADR unless the existing decisions cannot carry the design cleanly.

## Acceptance criteria

- [x] ADRs state that shared scoreboard data lives in root server domain modules, not inside individual page modules.
- [x] ADRs state that page modules keep local `Model` and `Message` for TEA state, form state, failures, and view state.
- [x] ADRs state that broadcasts carry the root game snapshot vocabulary and remain server-side only.
- [x] ADRs state that this app intentionally does not introduce `ToServer` or `ToClient` because it is still a server-component example.
- [x] `docs/sibling-scoreboard-comparison.md` is updated if the comparison now describes the old domain split incorrectly.
- [x] Writing follows repo style: no history narration, no byline, no em dash.

## Validation

- [x] Inspect the edited ADRs for current/intended design language rather than historical narration.
- [x] Run `rg "ToServer|ToClient" docs/adr docs/sibling-scoreboard-comparison.md` and confirm mentions explain the contrast, not an implementation plan for this app.

## Blocked by

None - can start immediately.

## Summary of Changes

Updated the server-component ADRs to describe root Server domain modules, page-local TEA state, server-side game snapshot broadcasts, and the intentional absence of `ToServer` and `ToClient` in this example. Updated the sibling comparison so it reflects the new server-side domain and broadcast contract instead of describing the server-component app as mostly implicit.
