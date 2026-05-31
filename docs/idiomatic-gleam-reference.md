# Gleam Style Guide for Agents

This guide is for agents writing or reviewing Gleam in this repo. It combines Gleam conventions with project rules. When a rule is project-specific, treat it as part of this baseline's design, not as a claim about every Gleam project.

## Hard Rules

### Annotate module functions

Every module function must have argument and return annotations. This includes private functions.

```gleam
fn calculate_total(amounts: List(Int), service_charge: Int) -> Int {
  int.sum(amounts) * service_charge
}
```

Do not leave return types inferred on module functions.

### Keep function and constant imports qualified

Import modules and call functions through their module name. Type names and constructors may be imported when it improves readability.

```gleam
import gleam/list
import gleam/string

pub fn reverse(input: String) -> String {
  input
  |> string.to_graphemes
  |> list.reverse
  |> string.concat
}
```

Do not import ordinary functions like this:

```gleam
import gleam/list.{reverse}
import gleam/string.{concat, to_graphemes}
```

### Use `Result` for failure and `Option` for absence

Use `Result` when the caller needs to distinguish success from failure.

```gleam
pub fn parse_id(input: String) -> Result(Int, Nil) {
  int.parse(input)
}
```

Use `Option` for optional state or absence that is not an error.

```gleam
pub type PageFilter {
  PageFilter(team: option.Option(String))
}
```

Do not use `Option` to hide a failure that needs handling. Do not use `Result` only to model an ordinary optional value.

### Avoid `panic` and `let assert` outside top-level setup

Library-style modules and page modules should return `Result` or model errors in their state. `panic` and `let assert` are acceptable only at application startup or another true crash boundary where continuing would be meaningless.

### Match domain variants explicitly

For domain custom types, match every variant. Do not use `_` to hide missing domain cases.

```gleam
case role {
  Student -> handle_student()
  Teacher -> handle_teacher()
}
```

Catch-all patterns are allowed at open boundaries, such as HTTP routing fallbacks, unknown status codes, and values intentionally ignored by an adapter.

### Do not recreate core library behavior

Use the Gleam core packages instead of rebuilding common behavior:

- `gleam_stdlib`
- `gleam_time`
- `gleam_http`
- `gleam_erlang`
- `gleam_otp`
- `gleam_javascript`

Use project dependencies such as Lustre, Mist, Modem, Marmot, and Sqlight through their public APIs.

### Keep tool configuration in `gleam.toml`

Put tool configuration under `tools.$TOOL_NAME` in `gleam.toml`.

```toml
[tools.marmot]
database = "db/scoreboard.db"
sql_dir = "src/server/sql"
output = "src/generated/sql"
```

Do not add unrelated tool config files unless the tool cannot read `gleam.toml`.

## Naming

### Use Gleam casing

Use `snake_case` for variables, functions, and constants. Use `PascalCase` for types and variants.

### Avoid abbreviations

Names should be readable without project lore.

```gleam
let capacity = 5
let session_id = auth.new_session_id()
```

Do not use names like `cap`, `cnt`, `sess`, or `ctx` in new code. Existing external names such as `req` from examples can be expanded at local boundaries when clarity matters.

### Treat acronyms as words

Use `Json`, `Http`, and `Url` style casing in custom names. Do not create names like `JSON` or `HTTP`.

### Default to singular domain module names

Domain modules should usually be singular, such as `server/context.gleam` or `server/broadcast.gleam`.

This repo has documented route-page exceptions:

- `server/src/server/public/pages/games.gleam`
- `server/src/server/public/pages/games/id_.gleam`
- `server/src/server/public/pages/teams/slug_.gleam`
- `server/src/server/admin/pages/games.gleam`

Follow the page convention for server pages.

### Name conversions as `x_to_y`

Use `x_to_y` for conversions when a conversion name is needed. If the module name already supplies the source type, use `to_y`.

```gleam
pub fn game_to_live_game(game: Game) -> LiveGame
pub fn to_string(id: GameId) -> String
```

## Module Boundaries

### Design around the domain and target split

In this repo, the target split is part of the architecture:

- `server`: server components, route models, pages, page data, broadcasts, database work
- `client`: Modem navigation helper only
- `shared`: intentionally unused until both client and server import the same code

Do not move page data, page views, route models, or broadcast types to `shared` by default.

### Do not split modules just to make functions smaller

Extract a helper only when it earns a name:

- behavior is reused
- the helper names a distinct domain decision
- it adapts or validates at a boundary
- it hides noisy mechanics that would distract from the workflow

Do not create private wrappers whose only job is to call one function with a different name.

### Keep page workflows together

Server page modules own their page model, messages, loading, update, view, broadcast subscriptions, and page-shaped data. Keep those workflows together unless there is a concrete boundary.

## Error Modeling

### Use descriptive errors

Error variants should describe what failed in terms useful to the caller.

```gleam
pub type QueryError {
  GameNotFound(id: Int)
  GameCouldNotBeCreated(reason: String)
  DatabaseError(reason: sqlight.Error)
}
```

Do not collapse every failure into `Error(Nil)` once the caller needs a message, status, or recovery path.

### Model invalid states out of existence

Use custom types when a pair of optional fields or booleans would allow invalid combinations.

```gleam
pub type SessionUser {
  SignedIn(user_id: Int)
  Guest
}
```

### Replace boolean parameters with named types when meaning can be confused

Booleans are fine for simple local checks. Avoid boolean parameters when two `Bool` values could be swapped or when a third state is plausible.

```gleam
pub type FinalState {
  Final
  NotFinal
}
```

## Boundary Patterns

### Use Mist for static files

When serving files through Mist, use `mist.send_file` instead of reading bytes manually unless there is a specific transformation.

### Use Lustre server component APIs directly

Do not create `ToServer`, `ToClient`, codecs, generated protocol modules, or an app-owned WebSocket protocol in this baseline. Lustre server components own browser communication.

### Use server effects for server-side work

Server component updates should return Lustre effects for database writes, route loading, and broadcast subscriptions. Do not hide these effects inside page helper calls.

### Use `server_component.select` for live updates

Use Lustre's server component selection pattern for server-side broadcast delivery. Broadcast payloads remain server-side; browsers receive DOM patches from their own server component runtime.

## Comments

Comment domain decisions, boundaries, non-obvious Lustre mechanics, and behavior that future agents may accidentally change.

Do not comment obvious assignments or restate function names in prose.

```gleam
// Good: explains why this is a boundary.
// Admin WebSocket requests are rejected before starting a component runtime.

// Bad: repeats the code.
// Set the content type header.
```

## Examples Must Compile

When adding examples to docs in this repo, make them either:

- small complete Gleam snippets that type-check in context
- explicitly marked pseudocode

Do not label incomplete or inconsistent code as "Good."
