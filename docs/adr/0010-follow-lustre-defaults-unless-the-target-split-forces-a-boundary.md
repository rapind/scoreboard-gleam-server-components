# Follow Lustre defaults unless the target split forces a boundary

The Baseline app is not a framework design exercise. It should follow Lustre server component examples by keeping each component's model, messages, update, and view together, and only split code into Client, Server, or Shared targets when the monorepo target boundary requires it.

The Shared target remains part of the monorepo shape, but it has no source responsibilities in the baseline. Code should move there only after both the JavaScript and Erlang targets actually import it.
