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

## Acceptance criteria

- [ ] Same-Mount link clicks update the URL and server component `path` attribute without a full page reload.
- [ ] Browser back/forward updates the server component `path` attribute.
- [ ] Public helper does not intercept `/admin` as an active Public Mount route.
- [ ] Admin helper only intercepts Admin Mount routes.
- [ ] Client target has no Lustre app model/update/view.
- [ ] `gleam check` passes in `client`.

## References

- `docs/adr/0011-use-modem-for-browser-navigation.md`
- `docs/adr/0002-keep-route-models-server-only.md`
- Modem docs: https://hexdocs.pm/modem/modem.html
