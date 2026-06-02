---
# scoreboard-sc-har6
title: Mirror unified domain and broadcast modelling in server components
status: todo
type: epic
priority: normal
tags:
    - architecture
    - server-components
created_at: 2026-06-02T18:01:21Z
updated_at: 2026-06-02T18:01:21Z
---

## What to build

Refactor the server-component scoreboard example so it mirrors the sibling unified app's domain modelling and broadcast vocabulary without pretending it has a browser-to-server wire protocol.

The target shape is:

- root server domain modules own canonical scoreboard data such as teams, game status, public summaries, game details, game snapshots, admin game rows, team detail, and standings rows
- server-component pages keep local TEA state and page messages for loading, forms, failures, and view state
- broadcasts use the same root domain vocabulary instead of a separate page-local live payload
- ADRs describe this intended design as the current architectural record

## Acceptance criteria

- [ ] Child beans cover ADR updates, root domain modelling, broadcast alignment, public page migration, admin page migration, and verification cleanup.
- [ ] The plan keeps `ToServer` and `ToClient` out of this server-component example.
- [ ] The plan keeps page-local `Model` and `Message` types in page modules.
- [ ] The plan includes guard searches and normal Gleam validation.

## Blocked by

None - can start immediately.
