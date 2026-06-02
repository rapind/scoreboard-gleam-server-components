# Use page-owned live interests for server-side pubsub

Pages explicitly declare broadcast subscriptions for the committed game changes they want to receive. A subscription is a server-side predicate over live updates: game matches an id, game involves a team, game is finalized, or all games. Component runtimes subscribe from the current page's subscriptions, and admin mutations publish game updates after writing scoreboard data. This keeps pages from receiving updates they cannot use without defining a `ToClient` protocol for the server-component app.

`Broadcast` and `BroadcastSubscription` live together in the Server target as the small app-level live-update contract. They are shared by the Public Mount and Admin Mount, but they are not part of the Client or Shared targets.

Pages expose subscriptions through a plain page-level function. Subscriptions are derived from the current page's route and visible state; they are not stored separately inside the page model.

The public games page subscribes to all game live updates in this baseline because it has no route-level query that narrows the list. Future filtered list pages can expose narrower subscriptions that match their route data.

The live-update contract currently has one broadcast event: `GameUpdated(game:)`. The game payload is the root Server domain game snapshot, which is the resulting committed game state after a score or finalization mutation.

Live interests and live updates are server-side only. Browsers receive the resulting server component runtime patches for their own connection, not raw pubsub topics or payloads.

Subscriptions follow Lustre's publish-subscribe example: a registry is passed into server component runtimes, and components use `server_component.select` to receive broadcast process messages as normal component messages. Page modules expose the subscriptions they want; Mount components own the select effect and registry mechanics.

Live updates carry a canonical game snapshot as resulting state, not deltas, so the initiating runtime can safely receive its own broadcast after already applying the local mutation result. Pages apply that snapshot to their current model or reload aggregate data from the database when the snapshot means derived state may have changed.

Broadcasts describe committed data changes only. Attempted actions, validation failures, and form state remain local mutation results.

Standings are derived from finalized game updates rather than broadcast as their own live update type.

The round-robin schedule is fixed data. Live updates are score and final-state updates for existing games, not schedule creation events. Standings pages react to game updates rather than receiving a separate `StandingsUpdated` broadcast.
