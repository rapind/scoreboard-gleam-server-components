# Use Marmot reset and cloned SQLite test databases

Marmot owns database setup for the Baseline app. Runtime database files are created with `gleam run -m marmot reset`, using checked-in migrations and seeds under `server/db`. The repository does not define a separate migration runner, seed runner, or development setup script.

Server tests that need database access use a shared test helper. The helper builds one template database with Marmot reset, opens it once, and clones it into a fresh in-memory SQLite connection for each test using SQLite's backup API through a small Erlang FFI module. Each cloned connection enables foreign keys before it is returned.

Feature tests use those cloned connections for page loading, authentication, and admin mutations. Tests may mutate their own clone freely because other tests receive separate in-memory databases. Tests assert observable database behavior, such as seeded rows and persisted mutation results, rather than testing Marmot's internal migration and seed ordering.

Runtime database files, template database files, and SQLite sidecar files stay ignored by git. Migrations, seeds, and Marmot SQL source files remain the checked-in source of truth.
