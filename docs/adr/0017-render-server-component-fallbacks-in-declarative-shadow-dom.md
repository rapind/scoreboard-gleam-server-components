# Render server component fallbacks in declarative shadow DOM

Initial HTTP documents render each Lustre server component with a declarative shadow DOM fallback. The fallback contains the same page view that the server component runtime will render after the browser opens its WebSocket, plus the same shadow-root styles used by the live component.

The server document emits the fallback through a shared mount helper:

- the custom element keeps the transport attributes, including `route`, `method`, `path`, `data-shell`, and `data-theme`
- the child fallback is a `<template shadowrootmode="open">`
- the template includes the Oat stylesheet and Scoreboard CSS before the page HTML

This gives direct HTTP requests useful HTML for public and admin pages, including `/games`, `/games/:id`, `/standings`, `/teams/:slug`, `/sign_in`, admin score desk pages, and not-found states. The fallback lives in the same shadow DOM styling context as the live server component, so first paint should match the mounted UI closely.

This is not Lustre hydration. The browser runtime still connects over WebSocket, receives the Lustre mount frame, clears the shadow root, and mounts the live server component view from the server-side model. To keep that remount visually quiet, Mount initialization and fallback rendering share the same initial route model loading path. Route-specific `initial_model` functions may synchronously load first-render data for this purpose, while later route changes still use Lustre effects for route loading and broadcast subscriptions.

The fallback is a generic Mount concern, not a per-page document concern. Public and Admin documents should call the shared component mount helper instead of hand-writing server component elements or light DOM fallbacks.
