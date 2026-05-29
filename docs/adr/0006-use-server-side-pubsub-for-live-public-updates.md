# Use page-owned live interests for server-side pubsub

Pages explicitly declare broadcast subscriptions for the committed game changes they want to receive. A subscription is a server-side predicate over live updates: game matches an id, game involves a team, game is finalized, or all games. Component runtimes subscribe from the current page's subscriptions, and admin mutations publish game updates after writing scoreboard data. This keeps pages from receiving updates they cannot use while avoiding the old `ToClient` protocol.

`Broadcast` and `BroadcastSubscription` live together in the Server target as the small app-level live-update contract. They are shared by the Public Mount and Admin Mount, but they are not part of the Client or Shared targets.

Pages expose subscriptions through a plain page-level function. Subscriptions are derived from the current page's route and visible state; they are not stored separately inside the page model.

The public games page subscribes to all game live updates in this baseline because it has no route-level query that narrows the list. Future filtered list pages can expose narrower subscriptions that match their route data.

`GameCreated(game:)` and `GameUpdated(game:)` use the same subscription matching rules. A created game can match an exact game subscription, team involvement, all games, and finalized-games only when the created payload is already final.

Live interests and live updates are server-side only. Browsers receive the resulting server component runtime patches for their own connection, not raw pubsub topics or payloads.

Subscriptions follow Lustre's publish-subscribe example: a registry is passed into server component runtimes, and components use `server_component.select` to receive broadcast process messages as normal component messages. Page modules expose the subscriptions they want; Mount components own the select effect and registry mechanics.

Live updates carry a canonical live game payload as resulting state, not deltas, so the initiating runtime can safely receive its own broadcast after already applying the local mutation result. Pages adapt that payload into their page-local data shapes, including standings rows derived from finalized games.

Broadcasts describe committed data changes only. Attempted actions, validation failures, and form state remain local mutation results.

Standings are derived from finalized game updates rather than broadcast as their own live update type.

Compared with the Generated app in `../scoreboard`, this keeps the same game-update interests for public games, public game detail, public team, and admin games pages. It intentionally differs by removing the separate `StandingsUpdated` broadcast; standings pages react to finalized game updates instead. It also adds a live `GameCreated(game:)` update so committed game creation can update other interested runtimes.

`GameCreated(game:)` interests are admin games, public games list, and public team pages for teams in the created game. Public game detail and standings pages do not subscribe to game creation.
