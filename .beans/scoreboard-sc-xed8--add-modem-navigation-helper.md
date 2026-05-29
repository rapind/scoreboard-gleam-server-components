---
# scoreboard-sc-xed8
title: Add Modem navigation helper
status: todo
type: task
priority: normal
created_at: 2026-05-29T08:31:25Z
updated_at: 2026-05-29T08:31:25Z
parent: scoreboard-sc-uw0g
blocked_by:
    - scoreboard-sc-96wz
---

## Goal

Implement the Client target as a browser-only Modem navigation helper, not a Lustre app.

## Scope

- Add client source that compiles to JavaScript and attaches navigation behavior around server component custom elements.
- Use Modem to intercept links belonging to the active Mount.
- Update browser history with push-state/pop-state behavior.
- Set the active server component element's `path` attribute to the new browser path.
- Do not import server route models or shared domain types.
- Do not define a client Lustre app or client TEA model/update/view.
- Cross-Mount navigation, such as Public to `/admin`, should use normal browser navigation.
- The helper must target existing server component elements and mutate their `path` attribute only. It must not render UI.
- The helper must ignore modified clicks, external links, downloads, targeted links, and links outside the active Mount.
- The helper must not import from `server/` or `shared/`.

## Acceptance criteria

- [ ] Same-Mount link clicks update the URL and server component `path` attribute without a full page reload.
- [ ] Browser back/forward updates the server component `path` attribute.
- [ ] Public helper does not intercept `/admin` as an active Public Mount route.
- [ ] Admin helper only intercepts Admin Mount routes.
- [ ] Client target has no Lustre app model/update/view.
- [ ] Navigation helper behavior has test or browser-smoke coverage.
- [ ] `gleam check` passes in `client`.
- [ ] `glinter` passes for the client target if configured there, or the bean summary states why it is server-only.
- [ ] Architecture guard confirms no client TEA, route model imports, or shared-domain imports were introduced.

## Testing expectations

Use red/green tests for pure route/path filtering helpers if they exist. Add browser or Node smoke coverage for DOM/history behavior if practical. Cover:

- same-Mount link click sets the server component `path` attribute
- browser back/forward updates the `path` attribute
- Public Mount navigation does not intercept `/admin`
- Admin Mount navigation does not intercept public routes
- no client Lustre app model/update/view is introduced
- modified clicks and external links are not intercepted

Do not create a client TEA test harness. The client target is a navigation helper only.

## References

- `docs/adr/0011-use-modem-for-browser-navigation.md`
- `docs/adr/0002-keep-route-models-server-only.md`
- Modem docs: https://hexdocs.pm/modem/modem.html
