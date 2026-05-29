# Keep Mount components in the Server target

Each Mount is implemented as a server-side Lustre component module that owns the runtime model, messages, update, and server-side effects. Server pages under `server/src/server/{public,admin}/pages` own their page model, messages, loading, update, page view, and broadcast subscriptions. The Mount component holds the current page and delegates page behavior to the active Server page.

Server pages expose a conventional set of plain functions such as `init`, `update`, `view`, `subscriptions`, and `handle_broadcast`. This is a naming convention, not a page framework or behavior type.

Each Server page owns its own message type. Mount component messages wrap page messages for the active page, so page-level domain types stay local without splitting the Mount into multiple server components.

Server pages also own their page-shaped data types. The baseline does not define shared domain types; similar display records can stay local to the pages that render them.
