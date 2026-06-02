# Keep Mount components in the Server target

Each Mount is implemented as a server-side Lustre component module that owns the runtime model, messages, update, and server-side effects. Server pages under `server/src/server/{public,admin}/pages` own their page model, messages, loading, update, page view, and broadcast subscriptions. The Mount component holds the current page and delegates page behavior to the active Server page.

Server pages expose a conventional set of plain functions such as `init`, `update`, `view`, `subscriptions`, and `handle_broadcast`. This is a naming convention, not a page framework or behavior type.

Each Server page owns its own `Model` and `Message` type. Mount component messages wrap page messages for the active page, so page-local TEA state stays local without splitting the Mount into multiple server components.

Shared scoreboard data lives in root Server domain modules under `server/src/server/domain`. Those modules own canonical data such as team identity, game status, public game summaries, game details, game snapshots, admin game rows, team details, and standings rows.

Page modules may still define local types for loading state, not-found state, form state, inline errors, and view-specific state. They should not define duplicate scoreboard domain records when a root Server domain type already names the same data.

This app does not introduce `ToServer` or `ToClient`. Browser events still become server-component page messages, and server outcomes still update the server-side component model. Root Server domain modules are shared app language, not a browser-to-server wire protocol.
