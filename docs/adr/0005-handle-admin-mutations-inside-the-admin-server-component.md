# Handle admin mutations inside the Admin server component

Admin score-desk actions are Lustre server component messages handled by the Admin Mount runtime. Sign-in uses HTTP because it sets cookies and redirects, but score changes, game creation, and finalization should update SQLite from the server-side component update path and return DOM patches over the existing WebSocket connection.
