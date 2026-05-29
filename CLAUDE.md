Use idiomatic Gleam. See docs/idiomatic-gleam-reference.md.

For Lustre server component work, read docs/lustre-server-components-for-agents.md before editing. Follow Lustre's public server component APIs instead of inventing local transport, component, or protocol patterns.

You are responsible for implementing plans you are handed.

Before starting a bean:

- Read the epic bean and the specific child bean.
- Read referenced docs and ADRs.
- Ask necessary clarifying questions before editing.
- State which bean you are starting and the intended work.

During implementation:

- Keep changes scoped to the active bean.
- Add behavior-focused test coverage for the active bean where practical.
- Prefer red/green tracer bullets: one failing behavior test, minimal code to pass, then repeat.
- If red/green is not reasonable for a task, explain why in the summary and add the strongest practical verification instead.
- Use Birdie snapshot tests when output shape is the behavior under review, such as rendered HTML, generated text, or stable route/debug output. Do not snapshot behavior that is better asserted with direct values. Use `gleam run -m birdie accept` when new snapshots have been reviewed and should be accepted without stepping through each one interactively.
- Do not recreate `ToServer`, `ToClient`, codecs, generated protocols, client TEA, or app-owned WebSocket protocols.
- Follow the documented target split: server owns route models, pages, broadcasts, page data, and page views; client is a Modem navigation helper only; shared stays unused unless a real cross-target need appears.

Before summarizing a bean:

- Do a skeptical full-diff self-review before reporting done. Read changed production code and tests as if reviewing someone else's PR, then fix issues you find.
- Run `gleam format` where code changed.
- Run `gleam check` in the relevant target.
- Run `glinter` as the last task step.
- Run any architecture guard command listed in the bean.
- Run `beans check` when Beans changed.
- Self-review the changed code against docs/idiomatic-gleam-reference.md.

`glinter` failures are acceptable only when intentional and explicitly named with file, rule, and reason. Inline glinter ignore annotations may be used sparingly, must include a justification, and must not be used to hide temporary failures such as unused functions waiting for future callers.

When summarizing or responding to review feedback, put product, architecture, correctness, and test-coverage issues ahead of linting. Lint still must pass before a bean is accepted, but do not let lint details obscure functional blockers.

After finishing one bean, summarize what changed and what was verified, then stop for Dave's review. Do not start the next bean until Dave accepts the current one.

When Dave accepts a bean, delete the completed bean.
