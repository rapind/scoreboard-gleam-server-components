# Lustre Server Components for Agents

This note is for agents working on the Scoreboard baseline. The goal is to stay on Lustre's server component path and avoid rebuilding pieces Lustre already gives us.

## The Rule

Use Lustre server components directly. Do not invent a framework around them.

In this baseline:

- One Public Mount is one Lustre server component.
- One Admin Mount is one Lustre server component.
- Each successful WebSocket connection gets its own server component runtime.
- Mounts are server-side TEA: `Model`, `Message`, `init`, `update`, `view`.
- The browser owns DOM patches through Lustre's client runtime.
- The Client target only helps navigation by setting the `path` attribute.

## Use Public Lustre APIs

Use these APIs before reaching for lower-level modules:

- Build apps with `lustre.application` or `lustre.component`.
- Configure component behavior with `lustre/component` options such as `on_attribute_change`, `open_shadow_root`, `adopt_styles`, `on_connect`, and `on_disconnect`.
- Start server component runtimes with `lustre.start_server_component`.
- Get the runtime subject with `server_component.subject`.
- Register and deregister clients with `server_component.register_subject` and `server_component.deregister_subject`.
- Decode browser runtime messages with `server_component.runtime_message_decoder`.
- Encode runtime client messages with `server_component.client_message_to_json`.
- Render the browser custom element with `server_component.element`.
- Use `server_component.route` for the transport route.
- Use `server_component.method(server_component.WebSocket)` unless a bean explicitly chooses another transport.
- Use `server_component.select` for server-side process messages such as live broadcasts.

Do not import `lustre/runtime/server/runtime` or `lustre/runtime/app` in app code unless the bean states why the public API is insufficient. In normal Scoreboard work, it is insufficient only if the task is changing the transport helper itself.

## What We Own

The baseline owns the integration boundary:

- HTTP routes that render the initial document.
- WebSocket routes that start one runtime per connection.
- Passing the initial browser path into the Mount before the first render.
- Decoding route paths into server-only route models.
- Server page loading, update, view, and page-local data.
- Server effects for database work.
- Server-side broadcast subscriptions through `server_component.select`.
- Cleanup of runtimes, sockets, test servers, and database connections.

The baseline does not own Lustre's internal runtime protocol.

## Initial HTTP Render

Direct browser hits such as `/games/42` must return an HTML document that contains the Lustre server component custom element.

That element must include:

- `route`: the WebSocket transport route, including the initial path in the query string, for example `/lustre/ws/public?path=/games/42`.
- `path`: the current browser path, for later navigation updates.
- `method`: WebSocket, if set explicitly.

The server component runtime starts from the path query before the first mount frame. Later same-Mount navigation changes the `path` attribute and the existing runtime loads the new route.

## WebSocket Transport

The transport helper is thin glue:

1. Extract the initial `path` query parameter from the upgrade request.
2. Start the Mount with `lustre.start_server_component(app, with: initial_path)`.
3. Register a process subject with `server_component.register_subject`.
4. Decode browser text frames with `server_component.runtime_message_decoder`.
5. Send decoded runtime messages to the runtime subject.
6. Send runtime client messages back with `server_component.client_message_to_json`.
7. On socket close, deregister the client and send `lustre.shutdown()`.
8. If the WebSocket upgrade fails after a runtime starts, send `lustre.shutdown()`.

Do not add `ToServer`, `ToClient`, codecs, dispatch tables, request/response messages, ETF, `term_to_binary`, or `binary_to_term`.

## Mount Components

A Mount component owns:

- Its current route.
- Its current page model.
- Mount messages that wrap active page messages.
- Path attribute changes.
- Server effects needed by the Mount.
- Broadcast selection when live updates are added.

Server pages own:

- Page model.
- Page message.
- Loading state.
- Update.
- View.
- Page-shaped data.
- `subscriptions` and `handle_broadcast` when live updates are added.

Keep page-shaped data in the page module. Do not move it to `shared` because it looks reusable.

## Testing

Test our boundary, not Lustre internals.

Good tests:

- `/games` direct HTTP render includes the public server component element and route for the current path.
- `/lustre/ws/public?path=/games` starts the Public Mount and the first frame contains public page content from seeded data.
- Changing the `path` attribute message loads a new current page.
- An invalid game id becomes a page-local not-found state without a database query.
- A failed SQL load logs or carries the error and renders a page-local failure state.
- WebSocket test cleanup runs before assertions that can fail.

Bad tests:

- Asserting Lustre JSON patch field names.
- Asserting only that the first WebSocket frame starts with `{`.
- Testing Mist's WebSocket handshake mechanics as product behavior.
- Directly testing temporary placeholder views after real route behavior exists.
- Checking old behavior after the replacement behavior is known.

## Error Handling

At boundaries, do not throw away errors.

For database effects:

- Log the SQL error at the effect boundary, or carry a useful reason in the page state.
- Do not collapse all failures into `LoadFailed` while discarding the actual error.
- Do not turn a failed child query into an empty successful result.

For route values:

- Invalid ids should become page-local not-found or invalid-route states before querying SQLite.
- Unknown paths should become the Mount's not-found page.

## Review Checklist

Before reporting a server component bean as done:

- Production routes call the new implementation.
- Public HTTP routes render initial documents, not 404s.
- WebSocket routes start runtimes through Lustre public APIs.
- Runtime cleanup happens on close and failed upgrade.
- Tests exercise app behavior through the strongest practical boundary.
- Tests clean up servers, sockets, database connections, and processes on failure paths.
- `gleam format --check`, `gleam check`, `gleam test`, and `glinter` pass.
- Architecture guards show no generated protocol, client TEA, ETF, or Erlang term serialization.
