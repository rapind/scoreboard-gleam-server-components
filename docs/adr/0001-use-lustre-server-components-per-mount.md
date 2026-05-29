# Use Lustre server components per Mount

Each Mount is backed by one Lustre server component, with the browser client runtime connected to the server component runtime over WebSocket. This keeps the Baseline app aligned with Lustre's default server component model and avoids reintroducing app-owned message protocols, per-page components, or alternate transports that would distract from the comparison with the Generated app.
