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

## Testing

### Server tests

```sh
cd server
gleam test
```

This runs all unit tests, integration tests, and end-to-end smoke tests. Smoke tests start fresh Mist servers on port 20_100+ and exercise the app through HTTP and WebSocket. They cover:

- Public page documents (games, game detail, standings, team) serve the correct Lustre server component shell via HTTP
- Admin score updates deliver live updates to subscribed WebSocket connections
- Admin auth boundary (sign-in, session, access control)

### Client navigation smoke

```sh
cd client
npm test
```

Runs a Node.js DOM simulation that verifies same-Mount navigation through the `path` attribute:

- Link clicks on public routes are intercepted, `path` attribute updates, history changes
- Admin route clicks are not intercepted by the public mount
- Popstate (back/forward) updates `path` for public routes, ignores admin routes

### Architecture guard

```sh
./scripts/guard-architecture.sh
```

Scans source and test code for forbidden protocol concepts (`ToServer`, `ToClient`, `term_to_binary`, `binary_to_term`, `ETF`, `External Term Format`, codec imports, client TEA patterns). Fails with a non-zero exit code if any are found.
