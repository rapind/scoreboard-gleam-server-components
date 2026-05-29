# Keep route models server-only

Route models live in the Server target. The Server target uses typed routes when handling direct URL requests and server component `path` attribute changes. The Client target does not import route models; it uses Modem to intercept active-Mount links, update browser history, and set the server component `path` attribute as a string.

This keeps the Shared target empty unless a future feature has code that both JavaScript and Erlang targets actually import. Client-side navigation does not need to understand typed page routes because the server component runtime owns page loading and rendering.

The initial document also renders the `path` attribute with the current browser path. The server component transport route includes the initial path as a query parameter so the WebSocket handler can start the runtime with the right route data. The Mount component owns the route load flow: initial page loads pass the current path or parsed route as server component start arguments and start the component with the current route data in its model, so the first server component render already contains the page data. Later client-side navigation updates the `path` attribute and lets the existing server component load the new route data.
