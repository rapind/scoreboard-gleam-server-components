# Allow generated Proute wiring only

The Baseline app may keep small hand-written generated-style Proute wiring under `server/src/generated/proute`, alongside feature-organized Marmot output under `server/src/generated/sql`. This wiring connects Elm Land-style page modules to Mount routes and page glue, but it must not reintroduce app-owned client-server protocols such as `ToServer`, `ToClient`, codecs, or dispatch layers because Lustre server components already handle browser communication through their runtime messages and DOM patches.

Server page module names follow the Generated app's route-file convention: module paths mirror URL paths under `server/src/server/{public,admin}/pages`, and dynamic segments use a trailing underscore, such as `games/id_.gleam` and `teams/slug_.gleam`.

Generated Proute modules are server-only for now. The Client target keeps
navigation simple by filtering active-Mount paths as strings and setting the
server component `path` attribute. The Server target parses that path into a
typed route and uses generated page glue for thin Lustre page dispatch: page
unions, page messages, route-to-page loading dispatch, update forwarding, and
view mapping. The generated page glue forwards route params and app context
into the matching page module's conventional functions rather than importing
database modules. Generated code names `server/page_context.PageContext`, which
this example aliases to the SQLite connection and declares explicitly in
`server/proute.toml` with `page_context_type`.

Every page module used by generated page glue, including `not_found_.gleam`,
exposes the same small Lustre page contract: `Model`, `Message`, `init`,
`initial_model`, `update`, and `view`. Page `init` and `initial_model` receive
`page_context` and a generated `query_params` bag. Routes with dynamic segments
also receive a generated `route_params` record so nested routes do not grow a
long list of loose parameters. The `query_params` bag stores decoded key/value
pairs because query strings are open-ended and can repeat keys. Pages that
mutate server state may accept page context in `update`; pages that do not need
it keep the smaller `update(model, msg)` shape.

Mount code owns path parsing, shell rendering, subscription subject lifecycle,
and server-component app construction. App-owned `subscriptions.gleam` modules
own receive-side broadcast policy: route subscriptions, loaded-page
subscriptions, and applying incoming broadcasts to pages. App-owned
`broadcasts.gleam` modules own push-side broadcast policy, such as publishing
events after admin mutations. Both concerns stay out of generated page glue
because they are server runtime and domain policy.
