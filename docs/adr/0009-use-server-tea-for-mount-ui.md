# Use Server TEA for Mount UI

Scoreboard Mount UI state lives in Lustre server component runtimes, not browser-running client applications. The Server target owns each Mount's `Model`, `Message`, `init`, `update`, and `view`; the Client target only owns a plain browser navigation helper that intercepts links, updates history, and sets the server component path attribute.

Page modules also keep local `Model` and `Message` types for page TEA state: loading, success, not-found, failure, form submissions, validation failures, and view-level state. Shared scoreboard data is separate from TEA state and lives in root Server domain modules.

The server-component example intentionally does not define `ToServer` or `ToClient`. Those root message types belong to the hydrated unified example, where browser and server exchange explicit data messages. In this app, browser-originated actions are server-component page messages, and server emissions become server-component runtime patches after the server-side model updates.
