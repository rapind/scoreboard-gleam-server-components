---
# scoreboard-sc-wmsy
title: Run architecture guards and finish domain refactor cleanup
status: todo
type: task
priority: normal
tags:
    - validation
    - cleanup
created_at: 2026-06-02T18:02:36Z
updated_at: 2026-06-02T18:02:36Z
parent: scoreboard-sc-har6
blocked_by:
    - scoreboard-sc-82ud
    - scoreboard-sc-3z0k
---

## Parent

scoreboard-sc-har6

## What to build

Do the final review pass for the domain and broadcast refactor. This bean is about catching drift: fake wire protocol additions, page-local duplicate domain types, stale ADR wording, formatting gaps, and generated or dependency changes that do not belong.

It should also decide what to do with any implementation scratch already present on the branch before the beans were created.

## Acceptance criteria

- [ ] No `ToServer` or `ToClient` protocol is introduced in the server-component example.
- [ ] Page-local `Model` and `Message` remain local to page modules.
- [ ] Shared scoreboard data types live under root server domain modules or have a documented reason to remain local.
- [ ] Broadcasts use root domain data and remain server-side.
- [ ] ADRs and comparison docs do not contradict the final code shape.
- [ ] Existing unrelated edits, including dependency manifest edits, are identified and either left alone or explicitly explained.

## Validation

- [ ] Run `gleam format` where Gleam code changed.
- [ ] Run `gleam check` in the relevant target.
- [ ] Run `glinter` as the last task step.
- [ ] Run architecture guard searches from the active beans, including searches for `ToServer`, `ToClient`, `LiveGame`, and remaining page-local shared domain type declarations.
- [ ] Run `beans check`.
- [ ] If Beans changed, confirm Beans integrity passes.

## Blocked by

- scoreboard-sc-82ud
- scoreboard-sc-3z0k
