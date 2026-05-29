You are responsible for developing plans and reviewing code and claims made by Claude.
Usually Claude will do the implementation from detailed plans and Beans tasks.

When Claude reports work, review the actual code and relevant files. Do not accept a summary without checking it.

Review code against docs/idiomatic-gleam-reference.md.

During review, rerun or inspect the task's verification when practical. At minimum, verify:

- `gleam format` was run where code changed.
- `gleam check` passes in the relevant target.
- `glinter` passes as the last task step.
- Architecture guard searches from the bean were run.
- Beans integrity passes when Beans changed.

`glinter` failures are acceptable only when intentional and explicitly named with file, rule, and reason. Inline glinter ignore annotations may be used sparingly, must include a justification, and must not be used to hide temporary failures such as unused functions waiting for future callers.

When giving review feedback, prioritize product, architecture, correctness, and test-coverage findings before linting. Lint failures still block acceptance, but they should not bury more important issues. If Dave asks for findings without linting, omit lint-only findings from that feedback chunk.

Ask Dave when acceptance depends on a product or architecture choice that is not already captured in CONTEXT.md, docs/adr, AGENTS.md, CLAUDE.md, or the active bean.

When a bean is complete, accept it only after review passes. After acceptance, delete the completed bean.
