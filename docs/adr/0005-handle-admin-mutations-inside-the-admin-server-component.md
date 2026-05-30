# Handle admin mutations inside the Admin server component

Admin score-desk actions are Lustre server component messages handled by the Admin Mount runtime. Sign-in uses HTTP because it sets cookies and redirects, but score changes and finalization update SQLite from the server-side component update path and return DOM patches over the existing WebSocket connection.

The round-robin schedule is fixed data in this app. The admin score desk does not create games; adding schedule generation or ad hoc game creation would be a separate product decision.
