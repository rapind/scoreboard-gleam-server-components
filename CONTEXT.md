# Scoreboard

Scoreboard is a small sports app used to clarify the shape of a hand-written Lustre server-components application.

## Language

**Baseline app**:
A hand-written implementation used to judge whether a generated version is worth building.
_Avoid_: Generator target, generated app

**Generated app**:
The separately generated implementation compared against the **Baseline app**.
_Avoid_: Framework output, generator target

**Existing framework**:
The Lustre server component framework used directly by the **Baseline app**.
_Avoid_: Generated framework, custom framework

**Lustre default**:
The shape recommended by Lustre documentation and examples.
_Avoid_: Custom baseline framework

**Server component**:
A Lustre component whose model and update run on the server while the browser runtime handles DOM patches and events.
_Avoid_: Plain SSR, REST endpoint, app-owned WebSocket protocol

**Server TEA**:
The Elm Architecture running inside a Lustre server component runtime.
_Avoid_: Client TEA, hydration

**Client TEA**:
A browser-running Lustre application that owns user interface state.
_Avoid_: Server component

**Public Mount**:
The user-facing scoreboard area rooted at `/`.
_Avoid_: Public app

**Admin Mount**:
The score desk area rooted at `/admin`.
_Avoid_: Admin app

**Client target**:
The JavaScript target in the monorepo, used only for the **Navigation helper** in the baseline.
_Avoid_: Client app, client Lustre app

**Navigation helper**:
Browser-only code that intercepts Mount links, updates history, and sets the **Path attribute**.
_Avoid_: Client UI app

**Modem**:
The browser navigation library used by the **Navigation helper**.
_Avoid_: Server router

**Active Mount route**:
A path that belongs to the Mount currently running in the browser.
_Avoid_: Any internal route

**Server target**:
The Erlang target in the monorepo.
_Avoid_: Server app

**Shared target**:
The target compiled for both JavaScript and Erlang, kept available but intentionally unused in the baseline.
_Avoid_: Shared app

**Shared code**:
Code that both the **Client target** and **Server target** actually need.
_Avoid_: Server-only code, client-only code, page view code, domain types by default

**Route model**:
A server-only typed representation of a URL inside a Mount.
_Avoid_: Browser route, shared route type

**Route wiring**:
Generated-style code that connects page modules to Mount route handling.
_Avoid_: App protocol, message dispatch

**Page convention**:
Elm Land-style file and page routing conventions used for Mount organization, where page module paths mirror URL paths and dynamic segments use a trailing underscore.
_Avoid_: Custom framework

**Server page**:
A server-owned page module under a Mount that owns page model, messages, loading, update, page view, and broadcast subscriptions.
_Avoid_: ToClient handler, shared page, client page

**Server page interface**:
A conventional set of page functions used by Mount components.
_Avoid_: Page behavior type, page framework

**Page message**:
A message type owned by one **Server page**.
_Avoid_: Global page message, ToServer

**Page data**:
The page-shaped data types owned by one **Server page**.
_Avoid_: Shared domain type, universal display type, generic row type

**Path attribute**:
The string server component attribute that carries the full current browser path for Mount navigation.
_Avoid_: Route attribute

**Initial render**:
The first render sent by a server component runtime after the browser client runtime connects.
_Avoid_: Hydration, data hydration

**Component runtime**:
One running instance of a Mount's **Server component** for a browser WebSocket connection.
_Avoid_: Shared Mount runtime, global component runtime

**Sign-in gate**:
The public code-based sign-in flow that grants access to the **Admin Mount**.
_Avoid_: Admin sign-in page

**Admin mutation**:
An Admin Mount action that changes scoreboard data.
_Avoid_: Admin HTTP form action

**Server effect**:
A Lustre effect run by a server component runtime for server-side work.
_Avoid_: Hidden side effect

**Select effect**:
The Lustre server component effect used to receive process messages as component messages.
_Avoid_: Custom runtime hook

**Server context**:
Server-owned dependencies passed to Mount components.
_Avoid_: Global runtime state, shared client state

**Marmot reset**:
The database setup command that creates a SQLite database from checked-in migrations and seeds.
_Avoid_: Custom setup script

**Test database**:
A fresh in-memory SQLite clone used by one server test.
_Avoid_: Shared runtime database, temp file database

**Template database**:
A cached SQLite database created from **Marmot reset** and cloned for tests.
_Avoid_: Per-test migrated database

**Live update**:
A server-side notification that lets an open Public Mount reflect changed scoreboard data.
_Avoid_: ToClient, client push

**Broadcast subscription**:
A page-declared predicate over **Live updates** for server-side broadcast delivery.
_Avoid_: Registry join, implicit subscription, sender-selected recipient

**Broadcast**:
The server-only app event type for committed live updates.
_Avoid_: ToClient event, client event

**GameUpdated**:
A **Live update** describing the resulting state of one game.
_Avoid_: GameUpdate, score response, score delta, standings update

**GameCreated**:
A **Live update** describing a newly created game.
_Avoid_: GameCreate, local create response

**Live game**:
The canonical game payload carried by game live updates.
_Avoid_: Page game, database row

**Mutation result**:
The local outcome of an **Admin mutation** for the component runtime that initiated it.
_Avoid_: Broadcast response

**Page error**:
The page-local failure state from loading a route.
_Avoid_: Mutation result

**Current page**:
The single active page model inside a Mount component runtime.
_Avoid_: Page slot

**Mount component**:
The server-side Lustre component module for one Mount.
_Avoid_: Page dispatcher, view-only module

## Relationships

- The **Baseline app** is compared against a separately generated version.
- The **Generated app** should be evaluated against the **Baseline app**.
- The **Baseline app** uses the **Existing framework** directly.
- The **Baseline app** follows the **Lustre default** unless the target split forces a boundary.
- A **Server component** is the only runtime UI model used by the **Baseline app**.
- Scoreboard Mounts use **Server TEA**, not **Client TEA**.
- The **Baseline app** contains exactly one **Public Mount** and one **Admin Mount**.
- Each Mount is backed by exactly one **Server component**.
- The **Client target** compiles to JavaScript.
- The **Client target** owns the **Navigation helper**.
- The **Navigation helper** is plain browser code, not **Client TEA**.
- The **Navigation helper** uses **Modem**.
- The **Navigation helper** intercepts only **Active Mount routes**.
- The **Client target** does not define a Lustre app in the baseline.
- The **Server target** compiles to Erlang.
- The **Shared target** compiles to JavaScript and Erlang.
- **Shared code** belongs in the **Shared target** only when both targets import it.
- The **Shared target** has no source responsibilities in the baseline.
- The baseline does not define shared domain types.
- Page views are **Server page** code in the baseline.
- **Route models** are **Server target** code.
- **Route wiring** may live under generated source directories.
- **Proute wiring** lives under `generated/proute`.
- The **Baseline app** uses the **Page convention** with Lustre server component transport.
- **Server pages** live under `server/src/server/{public,admin}/pages`.
- **Server page** module paths mirror Mount URL paths.
- Dynamic route segment **Server pages** use trailing underscore filenames.
- The **Client target** uses string paths for browser navigation.
- The **Server target** uses **Route models** for direct URL requests and the **Path attribute**.
- The **Path attribute** is parsed into a **Route model**.
- The **Initial render** includes the current route's data because the render is produced from the server-side model.
- Each browser WebSocket connection gets its own **Component runtime**.
- The **Sign-in gate** protects the **Admin Mount**.
- Unauthorized users do not get an **Admin Mount** **Component runtime**.
- The **Sign-in gate** is rendered with a public **Server component**.
- The **Sign-in gate** uses a sign-in code, not a password route.
- **Admin mutations** are handled as server component messages.
- **Admin mutations** perform database work through **Server effects**.
- **Marmot reset** owns runtime database setup.
- The baseline does not define a custom migration runner or seed runner.
- Server tests use **Test databases** for SQLite-backed behavior.
- A **Test database** is cloned from a **Template database**.
- The **Template database** is created through **Marmot reset**.
- Broadcast subscriptions use **Select effects**.
- **Server effects** use dependencies from the **Server context**.
- **Admin mutations** can produce **Live updates**.
- **Broadcast** and **Broadcast subscription** form the server-only live-update contract.
- Pages expose **Broadcast subscriptions** with a plain page-level function.
- Component runtimes subscribe from the current page's **Broadcast subscriptions**.
- Open component runtimes receive **Live updates** for subscribed topics.
- **Broadcast subscriptions** and **Live updates** are server-side; browsers receive only resulting server component patches.
- **Broadcast subscriptions** for game live updates can match by game id, team id, finalized status, or all games.
- **GameUpdated** carries a **Live game** payload and applies to every open component runtime whose current page either shows that game or derives visible state from it.
- **GameCreated** carries a **Live game** payload.
- **GameCreated** uses the same **Broadcast subscription** matching rules as **GameUpdated**.
- The public games page subscribes to all game live updates in the baseline.
- **Live updates** replace state; they are not deltas.
- A **Mutation result** belongs only to the component runtime that initiated the mutation.
- **Live updates** describe committed data changes, not attempted actions.
- A **Page error** is part of the **Current page**.
- Each **Component runtime** has one **Current page**.
- A **Mount component** owns its model, messages, update, and server-side effects.
- A **Server page** owns its page model, messages, loading, update, page view, and broadcast subscriptions.
- The **Server page interface** is a naming convention, not an abstraction layer.
- Each **Server page** owns its **Page message** type.
- Each **Server page** owns its **Page data**.
- **Mount component** messages wrap **Page messages** for the active page.
- A **Mount component** holds the **Current page** and delegates page behavior to the active **Server page**.
- The **Public Mount** has one **Mount component**.
- The **Admin Mount** has one **Mount component**.

## Example dialogue

> **Dev:** "Should the **Baseline app** keep generated protocol files so the generator has something to match?"
> **Domain expert:** "No. The **Baseline app** should show the shape we actually want by hand."
>
> **Dev:** "Should the **Baseline app** design a framework abstraction?"
> **Domain expert:** "No. It should use the **Existing framework** directly and follow the **Lustre default**."
>
> **Dev:** "Can we replace a **Server component** with server-rendered HTML and form posts?"
> **Domain expert:** "No. Here **Server component** means Lustre's server component model only."
>
> **Dev:** "Does the **Client target** own the Mount UI state?"
> **Domain expert:** "No. Mount UI state is **Server TEA**."
>
> **Dev:** "Is `/admin` a route inside the **Public Mount**?"
> **Domain expert:** "No. `/admin` is the **Admin Mount**; `/` is the **Public Mount**."
>
> **Dev:** "Should every page be its own **Server component**?"
> **Domain expert:** "No. Each Mount is one **Server component**; pages are route states inside it."
>
> **Dev:** "Is `client/` the client app?"
> **Domain expert:** "No. `client/` is the **Client target**; `server/` is the **Server target**; `shared/` is the **Shared target**."
>
> **Dev:** "Does the **Client target** render the scoreboard UI?"
> **Domain expert:** "No. It owns the **Navigation helper** only."
>
> **Dev:** "Should the **Navigation helper** be a Lustre app?"
> **Domain expert:** "No. It is plain browser code, not **Client TEA**."
>
> **Dev:** "Should **Modem** run inside a **Server component**?"
> **Domain expert:** "No. **Modem** is browser navigation for the **Navigation helper**."
>
> **Dev:** "Should Public navigation intercept `/admin`?"
> **Domain expert:** "No. The **Navigation helper** intercepts only **Active Mount routes**."
>
> **Dev:** "Should code move to the **Shared target** just because it compiles to both targets?"
> **Domain expert:** "No. Code is **Shared code** only when both targets need it."
>
> **Dev:** "Should direct URL hits and client-side link clicks use separate route definitions?"
> **Domain expert:** "Yes. The **Client target** uses string paths; the **Server target** owns the **Route model**."
>
> **Dev:** "Does **Route wiring** need `ToServer` or `ToClient`?"
> **Domain expert:** "No. Lustre server components own client-server communication through HTML and JSON diffs."
>
> **Dev:** "Should route and page wiring live under generated per-Mount subtrees?"
> **Domain expert:** "Yes. Proute owns more than route parsing now, so mount-specific generated modules live under `generated/proute/{mount}`."
>
> **Dev:** "Should navigation change Lustre's server component route?"
> **Domain expert:** "No. The server component route is the transport route; navigation changes the **Path attribute**."
>
> **Dev:** "Does a **Server component** need separate data hydration after it mounts?"
> **Domain expert:** "No. The **Initial render** is produced by the server component runtime from the server-side model."
>
> **Dev:** "Should all browsers share one **Component runtime** for a Mount?"
> **Domain expert:** "No. Each browser WebSocket connection gets its own **Component runtime**."
>
> **Dev:** "Is sign-in part of the authorized **Admin Mount**?"
> **Domain expert:** "No. The **Sign-in gate** grants access before the **Admin Mount** starts."
>
> **Dev:** "Should sign-in be plain HTML?"
> **Domain expert:** "No. The **Sign-in gate** is rendered with a public **Server component**, while credentials are submitted through HTTP."
>
> **Dev:** "Should the Baseline app include password sign-in routes?"
> **Domain expert:** "No. The **Sign-in gate** uses a sign-in code only."
>
> **Dev:** "Should score changes submit HTTP forms?"
> **Domain expert:** "No. Score changes are **Admin mutations** handled by the **Admin Mount** server component."
>
> **Dev:** "Should an **Admin mutation** write SQLite directly inside `update`?"
> **Domain expert:** "No. Database work runs through a **Server effect**."
>
> **Dev:** "Should broadcast subscriptions use a custom WebSocket runtime?"
> **Domain expert:** "No. They use Lustre **Select effects** like the publish-subscribe example."
>
> **Dev:** "Should Mount components reach for global database state?"
> **Domain expert:** "No. They receive server-owned dependencies through **Server context**."
>
> **Dev:** "Should the Baseline app define `dev/setup_db.gleam`?"
> **Domain expert:** "No. **Marmot reset** owns database setup."
>
> **Dev:** "Should every database test run migrations and seeds from scratch?"
> **Domain expert:** "No. Build one **Template database** with **Marmot reset**, then clone **Test databases** from it."
>
> **Dev:** "Are public score changes delivered through `ToClient`?"
> **Domain expert:** "No. Public score changes are **Live updates** inside the server component app."
>
> **Dev:** "Does a route implicitly subscribe to live data?"
> **Domain expert:** "No. Pages expose **Broadcast subscriptions** explicitly."
>
> **Dev:** "Should page modules call the registry directly?"
> **Domain expert:** "No. Page modules expose **Broadcast subscriptions**; Mount components perform the Select effect."
>
> **Dev:** "Are live pubsub payloads broadcast to browsers?"
> **Domain expert:** "No. **Live updates** are applied server-side; browsers receive only resulting server component patches."
>
> **Dev:** "Should a validation error be broadcast as a **Live update**?"
> **Domain expert:** "No. Validation errors are **Mutation results** for the initiating runtime."
>
> **Dev:** "Should an invalid form submission produce a **Live update**?"
> **Domain expert:** "No. **Live updates** describe committed data changes only."
>
> **Dev:** "Should **GameUpdated** say `increment Toronto by 1`?"
> **Domain expert:** "No. It carries the updated game payload so duplicate delivery is harmless."
>
> **Dev:** "Should **GameUpdated** carry a page-specific game type?"
> **Domain expert:** "No. It carries a **Live game** payload that pages adapt into their local data."
>
> **Dev:** "Should standings have a separate live update?"
> **Domain expert:** "No. Standings derive from finalized **GameUpdated** payloads."
>
> **Dev:** "Should inactive pages keep their models inside a Mount?"
> **Domain expert:** "No. A Mount runtime has one **Current page**."
>
> **Dev:** "Should a **Mount component** live in the **Shared target**?"
> **Domain expert:** "No. Page views and **Mount components** live in the **Server target**."
>
> **Dev:** "Should Server pages implement a common behavior record?"
> **Domain expert:** "No. Use a **Server page interface** convention with plain exported functions."
>
> **Dev:** "Should one Mount define every page message directly?"
> **Domain expert:** "No. Each **Server page** owns its **Page message**; the **Mount component** wraps it."
>
> **Dev:** "Should overlapping display records be forced into Shared?"
> **Domain expert:** "No. The baseline has no shared domain types; keep **Page data** local."

## Flagged ambiguities

- "chase goal" and "generator target" were used for this repo, but resolved to **Baseline app**: the hand-written app that the generated version is compared against.
- "framework" means Lustre server components here, not a new generated framework abstraction.
- "server component" means Lustre's **Server component**, not plain SSR or a custom app protocol.
- "app" was used for the Mount boundary, but resolved to **Public Mount** and **Admin Mount** because that matches the Generated app language.
