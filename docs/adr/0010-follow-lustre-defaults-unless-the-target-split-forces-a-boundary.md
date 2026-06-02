# Follow Lustre defaults unless the target split forces a boundary

The Baseline app is not a framework design exercise. It should follow Lustre server component examples by keeping each component's model, messages, update, and view together, and only split code into Client, Server, or Shared targets when the monorepo target boundary requires it.

The Shared target remains part of the monorepo shape, but it has no source responsibilities in the baseline. Code should move there only after both the JavaScript and Erlang targets actually import it.

Root Server domain modules are still part of the Server target. They are allowed when they name shared scoreboard data used by multiple server-component pages, mounts, or broadcasts. Moving those types to `server/src/server/domain` does not create a Shared target responsibility and does not imply a browser-visible API contract.
