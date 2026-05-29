# Idiomatic Gleam Reference for LLM Agents

This document distills Gleam's official conventions, patterns, and anti-patterns into a reference for LLM agents generating or reviewing Gleam code. Conventions and anti-patterns are rules: follow them always. Patterns should be applied when they benefit the code.

## Conventions

### Naming

Gleam enforces `snake_case` for variables, constants, and functions, and `PascalCase` for types and variants.

### Always use qualified imports for functions and constants

Functions and constants from other modules must use qualified syntax. Types and record constructors may be unqualified if readability isn't harmed.

```gleam
// Good
import gleam/list
import gleam/string

pub fn reverse(input: String) -> String {
  input
  |> string.to_graphemes
  |> list.reverse
  |> string.concat
}

// Bad
import gleam/list.{reverse}
import gleam/string.{to_graphemes, concat}

pub fn reverse(input: String) -> String {
  input
  |> to_graphemes
  |> reverse
  |> concat
}
```

### Annotate all module functions

Every module function must have annotations for argument types and return type.

```gleam
// Good
fn calculate_total(amounts: List(Int), service_charge: Int) -> Int {
  int.sum(amounts) * service_charge
}

// Bad: no annotations at all
fn calculate_total(amounts, service_charge) {
  int.sum(amounts) * service_charge
}

// Bad: missing return annotation
fn calculate_total(amounts: List(Int), service_charge: Int) {
  int.sum(amounts) * service_charge
}
```

### Use Result for fallible functions, never Option or panic

All functions that can succeed or fail must return `Result`. If there's no extra failure info, use `Nil` as the error type. Never return `Option` for fallible operations. Never panic, especially in libraries. Panicking may be acceptable only at the top level of application code.

```gleam
// Good
pub fn first(list: List(a)) -> Result(a, Nil) {
  case list {
    [item, ..] -> Ok(item)
    _ -> Error(Nil)
  }
}

// Bad: returns an option
pub fn first(list: List(a)) -> option.Option(a) { ... }

// Bad: panics on failure
pub fn first(list: List(a)) -> a {
  case list {
    [item, ..] -> item
    _ -> panic as "cannot get first of empty list"
  }
}
```

### Singular module names

Module names are singular, not plural. This applies to every segment of the path.

```gleam
// Good
import app/user
import app/payment/invoice

// Bad
import app/users
import app/payments/invoice
```

### Acronyms are single words

Write acronyms as single words in casing, not all-caps. Using `JSON` causes the BEAM compiler to generate `j_s_o_n`.

```gleam
// Good
let json: Json = build_json()

// Bad
let j_s_o_n: JSON = build_j_s_o_n()
```

### Conversion function naming: `x_to_y`

Use `x_to_y` for conversion functions. If the module name matches the type, omit the type prefix. If there's a name for the encoding/format, use it. If a more descriptive name exists, use that instead.

```gleam
// Good
pub fn json_to_string(data: Json) -> String
pub fn date_to_rfc3339(date: Date) -> String
pub fn round(data: Float) -> Int

// In src/my_app/identifier.gleam, use:
pub fn to_string(id: Identifier) -> String
// NOT: pub fn identifier_to_string(id: Identifier) -> String

// Bad
pub fn json_into_string(data: Json) -> String
pub fn json_as_string(data: Json) -> String
pub fn string_of_json(data: Json) -> String
pub fn date_to_string(date: Date) -> String
pub fn float_to_int(data: Float) -> Int
```

### Fallible function naming

Use domain-appropriate names for functions returning `Result`. Use the `try_` prefix only for result-aware variants of existing functions (e.g., `try_map` is `map` that short-circuits on error). Avoid abstract names like `monadic_bind`.

```gleam
// Good
pub fn parse_json(input: String) -> Result(Json, ParseError)
pub fn enqueue(job: BackgroundJob) -> Result(Nil, EnqueueError)
pub fn try_map(list: List(a), f: fn(a) -> Result(b, e)) -> Result(List(b), e)

// Bad
pub fn monadic_bind(list: List(a), f: fn(a) -> Result(b, e)) -> Result(List(b), e)
```

### Use the core libraries

The Gleam core team maintains these foundation packages. Do not replicate their functionality:

- `gleam_stdlib`
- `gleam_time`
- `gleam_http`
- `gleam_erlang`
- `gleam_otp`
- `gleam_javascript`

Do not create a new time type: use `gleam_time`'s `Timestamp`.

### Dev tool config goes in `gleam.toml`

Additional tooling configuration goes under `tools.$TOOL_NAME` in `gleam.toml`. Do not create dedicated config files like `my-tool.toml` or `config/my-tool.yaml`.

```toml
[tools.lustre.dev]
host = "0.0.0.0"

[tools.lustre.build]
minify = true
outdir = "../server/priv/static"
```

### Correct source directories

- `src/` — Application/library code. Can import from `dependencies` and `src/` only.
- `test/` — Tests. Can import from anywhere.
- `dev/` — Dev-only code (generators, scripts). Can import from anywhere.

## Patterns

### Design descriptive errors

Error variants should describe what went wrong in business domain terms. Each variant should carry contextual information. Wrap lower-level errors as fields rather than exposing dependency types directly.

```gleam
// Good
pub type NoteBookError {
  NoteAlreadyExists(path: String)
  NoteCouldNotBeCreated(path: String, reason: simplifile.FileError)
  NoteCouldNotBeRead(path: String, reason: simplifile.FileError)
  NoteInvalidFrontmatter(path: String, reason: tom.ParseError)
}

// Bad: not enough detail
pub type NotesError {
  NoteAlreadyExists
  NoteCouldNotBeCreated
  NoteCouldNotBeRead
  NoteInvalidFrontmatter
}

// Bad: designed around dependencies, not business domain
pub type NotesError {
  FileError(path: String, reason: simplifile.FileError)
  TomlError(path: String, reason: tom.ParseError)
}
```

### Make invalid states impossible

Use Gleam's type system to model your domain so that invalid combinations of data cannot be represented. Prefer custom type variants over `Option` fields that are implicitly correlated.

```gleam
// Bad: allows Visitor(Some(id), None) which is invalid
pub type Visitor {
  Visitor(id: Option(Int), email: Option(String))
}

// Good: invalid states are unrepresentable
pub type Visitor {
  LoggedInUser(id: Int, email: String)
  Guest
}
```

### Replace bools with custom types

Bools carry no domain meaning, are easily confused with other bools, and can't be extended to a third state. Use custom types instead.

```gleam
// Bad
pub type SchoolPerson {
  SchoolPerson(name: String, is_student: Bool)
}

// Good
pub type SchoolPerson {
  SchoolPerson(name: String, role: Role)
}

pub type Role {
  Student
  Teacher
}
```

### Comment liberally

Comments explain what the code does and why. They're valuable for multi-person projects and code maintained over time. Well-written code doesn't eliminate the need for comments.

### The sans-io pattern

Design API clients so they don't depend on any particular HTTP client. Each API action gets two functions: one that constructs a request, one that parses the response. The library user controls HTTP sending, which makes the library usable on any target (Erlang, JavaScript) and allows custom rate limiting, retries, etc.

```gleam
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}

pub fn create_user_request(name: String) -> Request(String) {
  request.new()
  |> request.set_method(Post)
  |> request.set_host("example.com")
  |> request.set_body(json.to_string(json.object([#("name", name)])))
  |> request.prepend_header("accept", "application/json")
  |> request.prepend_header("content-type", "application/json")
}

pub fn create_user_response(response: Response(String)) -> Result(Nil, ApiError) {
  case response.status {
    201 -> Ok(User(name: response.body))
    409 -> Error(UserNameAlreadyInUse)
    429 -> Error(RateLimitWasHit)
    code -> Error(GotUnexpectedResponse(code, response.body))
  }
}
```

Do not take an HTTP-sending function as an argument: that forces a specific function signature, making cross-target use impossible.

### The builder pattern

A flexible way to construct records with many optional fields. Required fields go in the initializer; optional fields get builder functions that take and return the builder value.

```gleam
// Usage
button.new(text: "Continue")
|> button.colour("green")
|> button.large
|> button.to_html

// Implementation
pub type Button {
  Button(text: String, colour: String, classes: Set(String))
}

pub fn new(text text: String) -> Button {
  Button(text:, colour: "pink", classes: set.new())
}

pub fn colour(button: Button, value: String) -> Button {
  Button(..button, colour: value)
}

pub fn large(button: Button) -> Button {
  let classes = button.classes |> set.delete("small") |> set.insert("large")
  Button(..button, classes:)
}
```

The builder record can be opaque (forcing use of builder functions) or transparent (allowing direct construction when full control is needed).

## Anti-patterns

### Abbreviations

Never abbreviate names. Abbreviations are ambiguous and hurt readability, especially across different backgrounds and cultures.

```gleam
// Bad
let cap = 5
let cnt = proc_dat(ss)

// Good
let capacity = 5
let continuation = process_data(session)
```

### Fragmented modules

Do not prematurely split modules. Large modules are not inherently a problem. Focus on the business domain and the best API for users. An API split across many modules is harder to understand, requires more boilerplate, and encourages overlapping functionality. The best APIs are small and focused.

Signs you've split too much: import cycles, needing many imports for a simple task.

```gleam
// Bad
import my_library/client
import my_library/config
import my_library/decode
import my_library/error
import my_library/parser
import my_library/types

// Good
import my_library
```

This anti-pattern is especially common in AI-generated code.

### Panicking in libraries

Libraries must not use `panic` or `let assert`. Panicking takes control away from library users and prevents error handling. The exception is libraries about OTP, where supervision trees provide non-local error handling: panicking may be appropriate there with a well-designed supervision tree.

### Global namespace pollution

Gleam has a global module namespace (inherited from the BEAM). Two packages defining the same module name will cause compilation failure. Always namespace your modules under a directory matching your package name.

```sh
# Good
src/
├── my_package.gleam
└── my_package/
    ├── distribution.gleam
    └── inventory.gleam

# Bad
src/
├── distribution.gleam
├── inventory.gleam
└── my_package.gleam
```

### Namespace trespassing

Do not place modules in a top-level directory that belongs to another package. For example, do not put modules in `src/lustre/` unless you maintain the `lustre` package.

### Grouping by design pattern

Always design module boundaries around the business domain, not around code categories, design patterns, or category theory concepts.

```gleam
// Bad: kind grouping
import app/constants
import app/functions
import app/types
import app/utilities

// Bad: design pattern grouping
import app/controllers/user_controller
import app/decorator/user_decorator
import app/model/user_model
import app/services/user_service
import app/views/user_view

// Good: business domain grouping
import app/stock
import app/billing
```

### Check-then-assert

Never check a value's state with a boolean guard, then assert the state inside the branch. This is a procedural anti-pattern. Use pattern matching or combinators (`result.try`, `result.map`, `use`) instead.

```gleam
// Bad: check then assert
case result.is_ok(data) {
  True -> {
    let assert Ok(value) = data
    process(value)
  }
  False -> data
}

// Bad: check then assert with `use`
use <- bool.guard(when: result.is_error(data), return: data)
let assert Ok(value) = data
process(data)

// Good: pattern matching
case data {
  Ok(value) -> process(value)
  Error(e) -> Error(e)
}

// Good: combinators
data |> result.try(process)

// Good: combinators with `use`
use value <- result.try(data)
process(value)
```

### Using Dynamic with FFI

Never use `gleam/dynamic.Dynamic` to represent types from other languages. `Dynamic` means "any type at all," so any value can be passed, causing runtime errors. Create a custom type that represents exactly the expected shape.

```gleam
// Good
pub type Buffer
pub fn byte_size(data: Buffer) -> Int

// Bad
import gleam/dynamic.{type Dynamic}
pub fn byte_size(data: Dynamic) -> Int
```

### Match all variants (no catch-all patterns)

Never use a catch-all pattern (`_`) at the end of a `case` expression. It disables exhaustiveness checking, so adding a new variant won't produce compiler errors where the code needs updating.

```gleam
// Bad: assumes all non-Student variants are teachers
case role {
  Student -> handle_student()
  _ -> handle_teacher()
}

// Good: cannot silently become incorrect
case role {
  Student -> handle_student()
  Teacher -> handle_teacher()
}
```

### Category theory overuse

Do not create complex category-theory-based abstractions. Gleam lacks the ergonomics for them and lacks compiler/runtime optimizations to erase their overhead. Solve specific problems with specific solutions.

```gleam
// Bad: abstract style
pub fn sum(data: a, monoid: Monoid(a), catamorphism: Catamorphism(a, b)) -> b {
  catamorphism.apply(data, monoid.empty, monoid.append)
}

// Good: concrete style
pub fn total_cost(costs: List(Int)) -> Int {
  int.sum(costs)
}
```
