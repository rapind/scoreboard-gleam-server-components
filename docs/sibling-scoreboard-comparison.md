# Sibling Scoreboard Comparison

This document tracks differences between this Lustre server-component app and the
sibling hydrated scoreboard app. It is a working comparison log, not a decision
record.

## Initial Load Measurements

Measured on May 30, 2026 during local side-by-side testing.

| App | Initial resources | Initial socket traffic | Initial rendering model |
| --- | ---: | ---: | --- |
| Server-component scoreboard (`scoreboard-sc`) | 397 kB | 27 kB | Server-rendered fallback, then server-component WebSocket mount frame |
| Sibling scoreboard | 1.1 MB | 0 kB | Hydrated client app with initial data embedded in flags |

The server-component app currently pays less up front in static resources, but
then sends a non-trivial initial WebSocket payload. The sibling app pays more in
JavaScript resources, but does not need an initial socket payload because the
HTML is hydrated with embedded initial data.

The initial resource numbers are local development measurements. The sibling
bundle is not yet minified or gzip-compressed here, and in production it should
also be cacheable across visits. That makes the 1.1 MB initial-resource figure a
development signal, not a production bundle verdict.

## Production Bundle Estimate

Measured on May 30, 2026 with a one-off `esbuild` bundle of the generated
JavaScript output. These files were written to `/tmp` and were not served by the
apps during the browser measurements.

| App / entry | Minified bundle | Gzip size |
| --- | ---: | ---: |
| Sibling public client | 96.9 kB | 28.9 kB |
| Sibling admin client | 87.0 kB | 26.5 kB |
| Server-component client helper | 6.1 kB | 2.5 kB |
| Server-component Lustre runtime | 14.2 kB | 5.5 kB |

The sibling app loaded roughly 120 separate JavaScript files in local dev. That
explains the large dev-console resource total: the app is currently served as
raw generated ESM, with separate requests, unminified source, repeated import
boilerplate, and no gzip. Bundling collapses the public client to about one
tenth of the observed dev resource size before gzip, and gzip brings it under
30 kB.

At that size, the sibling app's JavaScript bundle is unlikely to matter much for
production load time, especially after browser caching. The more meaningful
load and navigation differences are socket round trips, initial socket payload,
server work, and whether navigation sends compact ETF domain data or rendered
VDOM patches.

The current read is that the sibling app wins overall production size, especially
for repeat visits such as admins who return to the same app and benefit from a
cached bundle. The server-component app ships a smaller custom client helper,
but it still needs the server-component runtime and pays initial and navigation
socket payload costs.

One caveat: the one-off `esbuild` bundle emitted a warning about a Lustre runtime
import of `Dict.delete` where the generated stdlib export is `delete$`. Treat
the numbers as useful size estimates, but smoke-test bundled output before using
it as a production build path.

## Navigation Measurements

Observed when navigating between public Standings and public Games.

| App | Destination | Messages | Observed payloads |
| --- | --- | ---: | --- |
| Server-component scoreboard (`scoreboard-sc`) | Games | 3 | 41 B up, ~1 kB down, 19.4 kB down |
| Server-component scoreboard (`scoreboard-sc`) | Standings | 3 | 41 B up, ~1 kB down, 3.7 kB down |
| Sibling scoreboard | Games | 4 | 31 B up, 31 B up, 11 B down, 2.5 kB down |
| Sibling scoreboard | Standings | 4 | 35 B up, 35 B up, 11 B down, 493 B down |

The server-component app sends two patches after a navigation attribute change.
The first patch is roughly 1 kB and covers route shell changes such as heading
text, page title/metadata, and active navigation state. The second patch is the
page body and varies with page size:

| Destination page | Page-body patch |
| --- | ---: |
| Standings | 3.7 kB |
| Games | 19.4 kB |

The server-component app sends larger DOM-diff payloads because the server owns
the render tree and sends VDOM patches. The sibling app sends smaller data
messages because rendering happens in the hydrated client app.

The gap appears to grow with the amount of page data. That matches the expected
shape from earlier ETF-versus-JSON benchmarking: ETF stays compact for repeated
domain data, while the server-component protocol sends rendered VDOM patch
structure as well as the user-visible values. The current measurements only
cover two routes, so this is a working hypothesis to verify with a broader data
size benchmark.

The sibling app has its own possible optimization: its two small upstream
messages appear to be a page-init frame followed by the page's initial load
command. The Games route sends two 31 B upstream messages; the Standings route
sends two 35 B upstream messages. That has been captured as a bean in the
sibling repo.

## Performance Read

The current read is that the sibling app wins on performance.

On the server, this is clear: after data is loaded, the sibling app mostly
encodes domain data to ETF. The server-component app renders the page, computes
VDOM diffs, and serializes patch structures. That is more work than encoding the
domain term.

On the client, the sibling app likely wins, but this still needs direct browser
CPU measurement. The sibling app decodes ETF, updates local state, and lets
Lustre render/diff in the browser. The server-component app parses VDOM patch
messages and applies server-owned DOM changes. Given the measured patch sizes,
especially on list-heavy pages, the client-side cost is unlikely to favor the
server-component path.

## Rendering And Hydration

The sibling app wins on hydration: it uses actual client hydration with initial
data embedded in the HTML, so it does not need an initial socket payload to
produce the loaded page.

The server-component app does not get true Lustre hydration. Its declarative
shadow DOM fallback renders useful initial HTML for public and admin pages, then
the server-component runtime mounts over the WebSocket. That pseudo-hydration is
still adequate for SEO and basic HTML inspection because `curl` receives the page
content, but it is not parity with the sibling app's hydrated runtime behavior.

## Shadow DOM Fit

Shadow DOM is an interesting but context-dependent part of the
server-component model.

For a dedicated public or admin app shell, it looks more like unnecessary
overhead and can be a pain: styling, browser tests, inspection, and integration
all have another boundary to cross. In that shape, the sibling app's normal DOM
and real hydration are a better fit.

That is awkward because admin apps are also where server components are
otherwise appealing: keeping data access, mutations, and authorization on the
server is a natural fit for an admin surface. In this prototype, Shadow DOM makes
that fit worse rather than better because the admin app wants to own the page,
not be isolated from it.

For an embedded scoreboard widget, Shadow DOM could be useful. Style isolation,
DOM isolation, and a self-contained server-owned mount are more valuable when
the scoreboard is dropped into someone else's page instead of owning the whole
application surface.

The sibling architecture could still opt into Shadow DOM for an embedded build
if that product shape needs isolation. That makes Shadow DOM feel more like a
deployment choice than a reason to force every server-component app into a
shadow-root boundary.

## Ergonomics Comparison

This comparison ignores code inside `generated/` directories in both apps. That
keeps the focus on code a developer authors and reviews.

| Area | Server-component app | Sibling app | Current read |
| --- | --- | --- | --- |
| Authored source size | About 4.6k lines across `server/src` and `client/src` | About 3.4k lines across `server/src`, `client/src`, and `shared/src` | Raw LOC does not prove the SC app is smaller |
| Public page authoring | One server page module owns model, data load, update, view, subscriptions, and broadcast handling | Page behavior is split across server handler, shared view/init requests, client model/handlers, shared domain/API types, and mount shell wiring | SC is easier to follow locally |
| Admin mutations | Browser event becomes a server-component message; server update validates, writes DB, updates model, and broadcasts | Client sends ToServer command; server handler writes DB and sends ToClient result; client handles saved/error/live-update messages | SC is ergonomically cleaner |
| SSR/hydration | Added separate synchronous initial models plus declarative-shadow fallback | Initial data flows through the same ToClient events used by hydration | Sibling is conceptually cleaner here |
| Protocol contracts | Explicit root Server domain and broadcast contracts, with page-local server-component messages | Explicit ToServer/ToClient/domain contracts | Sibling has clearer browser/server boundaries; SC now has clearer server-side domain language |
| Navigation shell | Public/admin mount modules manually map route, page model, message wrapping, subscriptions, and views | Client shell manually maps route, initial load commands, ToClient dispatch, and views | Both have shell ceremony |
| Testing | Shadow DOM and runtime mount make browser assertions and SSR snapshots more awkward | Hydrated normal DOM is easier to inspect, but protocol and generated-runtime tests are heavier | Mixed, with SC paying a Shadow DOM tax |

The server-component app feels better when working on a single server-owned page.
For example, the public Games page keeps data loading, page state, rendering, and
live update handling together in one authored module. The admin score desk is
even more favorable to server components: validation, mutation, database writes,
model updates, and fanout all happen on the server without designing an explicit
client/server command protocol.

The sibling app has more authored touch points for a feature. A public page often
needs shared domain/API types, a server handler, shared rendering, client page
state, and client shell wiring. That is more ceremony, and it can feel like
paying a framework tax before the page does anything interesting.

The sibling app's ceremony is not wasted, though. The explicit ToServer,
ToClient, and shared domain contracts are what enable true hydration, compact ETF
payloads, and client-side rendering from data. The server-component app keeps
root Server domain and broadcast contracts for authoring clarity, but it does not
define a browser/server message protocol. Its hidden protocol cost still shows up
in runtime behavior: initial VDOM mount frames, larger navigation patches,
pseudo-hydration glue, and Shadow DOM testing friction.

Current ergonomics read: server components win the local authoring experience,
especially for admin-style features. The sibling app wins architectural
explicitness and production behavior. The deciding question is whether the
server-component authoring win is large enough to justify weaker performance,
non-hydrated runtime behavior, and Shadow DOM friction.

## Differences To Enumerate

- Static resource weight.
- Initial WebSocket payload.
- Navigation WebSocket payload shape.
- Whether initial data is embedded in HTML or requested after connect.
- Whether the app uses real hydration or server-rendered fallback plus runtime mount.
- Whether the client renders from data or adopts server-owned VDOM patches.
- Flash behavior during first mount.
- Whether Shadow DOM is useful isolation or unnecessary app-shell overhead.
- Ability to inspect complete page content with `curl`.
- Cost of shipping route/page rendering logic to the browser.
- Cost of keeping page rendering logic on the server.
