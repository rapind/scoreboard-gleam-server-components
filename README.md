# Scoreboard

Scoreboard is a small sports app with a public scoreboard and an admin score desk.

This project serves as a baseline to compare our other generated version (../scoreboard) to, to determine if it's even worth doing.

This project uses Lustre server components.

Admin pages require authentication and authorization with the admin role.

## Setup

```sh
cd server
gleam run -m marmot reset
```

This creates `server/db/scoreboard.db` from checked-in migrations and seeds using Marmot's built-in reset command. The database file is git-ignored; migrations and seeds are the source of truth.

### Demo accounts

| Email | Password | Sign-in code | Role |
|---|---|---|---|
| admin@example.com | admin | A1Z9Q | admin |
| fan@example.com | fan | A1Z9Q | fan |

## Marmot

Marmot generates Gleam SQL modules from the raw SQL files under `server/src/server/sql/`. To regenerate:

```sh
cd server
gleam run -m marmot reset    # Marmot needs the database to validate SQL
gleam run -m marmot
```

Generated modules land in `server/src/generated/sql/` and are checked in.
