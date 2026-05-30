# Use encrypted session and device preference cookies

The Baseline app stores browser-local state in two cookie envelopes with different security properties.

`_scoreboard_session` is the server-owned session cookie. It contains secure session fields such as `user_id`, encoded as a versioned query-style key-value payload, encrypted and authenticated with AES-256-GCM, and sent with `HttpOnly`, `Path=/`, and `SameSite=Lax`. The encryption key comes from `SCOREBOARD_SECRET_KEY_BASE`, which must be a base64-encoded 32-byte secret. JavaScript must not read or write this cookie.

`_scoreboard_device` is the browser-owned device preference cookie. It uses the same versioned query-style key-value payload shape, but it is not encrypted and is not `HttpOnly` because browser helpers may update non-sensitive preferences directly. It starts with `dark_mode=1|0` and can later carry locale or drawer preferences. Server code treats it as untrusted input, validates known fields, and falls back to defaults for malformed values.

Server-rendered documents read both cookies before the first render. Session identity controls authorization and authenticated layout context. Device preferences control presentation such as dark mode before first paint. The Client target may contain small browser chrome helpers that update `_scoreboard_device`, but it must not become a Client TEA app or own page state.

Both cookie payloads use the same logical shape, such as `v=1&user_id=1` or `v=1&dark_mode=1`, so future fields can be added without changing the envelope model. Cookie parsing and setting should use `gleam_http` helpers where practical. The app does not use Erlang term serialization for cookie payloads.
