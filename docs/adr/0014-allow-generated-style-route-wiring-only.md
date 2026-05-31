# Allow generated Proute wiring only

The Baseline app may keep small hand-written generated-style Proute wiring under `server/src/generated/proute`, alongside feature-organized Marmot output under `server/src/generated/sql`. This wiring connects Elm Land-style page modules to Mount routes and page glue, but it must not reintroduce app-owned client-server protocols such as `ToServer`, `ToClient`, codecs, or dispatch layers because Lustre server components already handle browser communication through their runtime messages and DOM patches.

Server page module names follow the Generated app's route-file convention: module paths mirror URL paths under `server/src/server/{public,admin}/pages`, and dynamic segments use a trailing underscore, such as `games/id_.gleam` and `teams/slug_.gleam`.

Generated Proute modules are server-only for now. The Client target keeps navigation simple by filtering active-Mount paths as strings and setting the server component `path` attribute; the Server target parses that path into a typed route and uses generated page glue to load, update, render, and subscribe the active page.
