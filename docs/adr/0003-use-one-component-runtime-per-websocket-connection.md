# Use one component runtime per WebSocket connection

Each browser WebSocket connection gets its own server component runtime for the Mount it connects to. Lustre supports registering multiple clients to one runtime, but Scoreboard's route state, form state, and authorization context are per browser connection, so sharing a runtime would turn user interface state into global state.
