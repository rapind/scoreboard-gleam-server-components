# Keep sign-in outside the authorized Admin Mount

Unauthenticated requests for `/admin` are redirected to the public sign-in gate with a return path. The Admin Mount is only started for authorized admin users, and the Admin WebSocket endpoint rejects unauthenticated connections before creating a component runtime. The sign-in UI is rendered with a public server component at `/sign_in`, and users authenticate with the seeded sign-in code. Credential submission uses HTTP so cookies and redirects stay at the HTTP boundary. The baseline does not include a password sign-in route.
