# Use Server TEA for Mount UI

Scoreboard Mount UI state lives in Lustre server component runtimes, not browser-running client applications. The Server target owns each Mount's `Model`, `Message`, `init`, `update`, and `view`; the Client target only owns a plain browser navigation helper that intercepts links, updates history, and sets the server component path attribute.
