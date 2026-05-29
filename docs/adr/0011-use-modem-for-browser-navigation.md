# Use Modem for browser navigation

The Client target uses Modem to intercept in-Mount links, update browser history, and set the server component `path` attribute. Lustre server components provide the runtime transport and attribute/property change hooks, but they do not replace browser-side URL and history handling. The navigation helper only intercepts active-Mount routes; cross-Mount links use normal browser navigation so the Server target can serve the other Mount and enforce its boundary.

The Client target does not define a Lustre app in this baseline. It only attaches browser navigation behavior around the server component custom elements.
