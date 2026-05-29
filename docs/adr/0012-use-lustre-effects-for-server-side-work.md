# Use Lustre effects for server-side work

Server component updates return Lustre effects for database writes, route data loading, and live-update subscriptions instead of performing hidden side effects inside `update`. The component still runs on the server, but it keeps Lustre's Model-View-Update shape: messages describe events, update transitions model state, and effects perform work.
