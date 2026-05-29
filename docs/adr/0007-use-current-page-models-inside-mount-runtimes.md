# Use current page models inside Mount runtimes

Each Mount component runtime stores one current page model rather than keeping separate model slots for every page. A runtime is per WebSocket connection, so inactive page state does not need to be preserved, and live updates can be applied to the current page only when it contains the changed data.
