# Pass server context to Mount components

Mount component constructors receive a server context containing server-owned dependencies such as the SQLite connection and live-update hub. Server effects close over that context instead of using globals, while the context remains outside the Shared and Client targets.
