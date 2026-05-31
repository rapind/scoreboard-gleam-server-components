//// Admin server-component mount.
////
//// This mount starts after the HTTP layer has already checked the admin
//// session. From this point on the module can focus on admin page composition:
//// generated routes choose the active page, page modules own page state, and
//// this mount owns the shared admin shell plus broadcast fanout.
////
//// The admin tree is deliberately shaped like the public tree. `/admin` and
//// `/admin/games` are distinct routes, but both render the score desk workflow.
//// That teaches the route rule without hiding it behind a generated alias.

import generated/routes/admin.{type Route, AdminGames, AdminHome, NotFound}
import gleam/erlang/process
import lustre
import lustre/attribute
import lustre/component
import lustre/effect.{type Effect}
import lustre/element
import lustre/element/html
import lustre/server_component
import server/admin/pages/games as games_page
import server/admin/pages/home_ as home_page
import server/admin/pages/not_found_ as not_found_page
import server/broadcast.{type Broadcast, type Registry}
import server/ui
import sqlight

/// State for the whole admin mount.
///
/// The page model tells us what to render. The route tells us why that page is
/// active, which matters for explanations, active nav, and routes like
/// `AdminHome | AdminGames` that share one workflow.
pub type Model {
  Model(current_page: Page, current_route: Route)
}

/// The page model currently owned by this mount.
///
/// The score desk has its own page model. The not-found page does not need page
/// state, so it is represented directly in the mount.
pub type Page {
  AdminGamesPage(model: games_page.Model)
  AdminNotFoundPage
}

/// Messages handled by the admin mount.
///
/// Path changes come from browser navigation, broadcasts come from score changes
/// in any tab, and score desk messages are lifted from the page module.
pub type Message {
  PathChanged(path: String)
  BroadcastReceived(broadcast: Broadcast)
  AdminGamesMsg(msg: games_page.Message)
}

//
// Entry Points
//

/// Build the authorized admin Lustre server-component app.
///
/// Authorization happens before this app is rendered. This function only wires
/// the live server component behavior for an already-authorized admin session.
pub fn app(
  db db: sqlight.Connection,
  registry registry: Registry,
) -> lustre.App(String, Model, Message) {
  lustre.component(
    init: fn(p) { init(db:, registry:, initial_path: p) },
    update: fn(model, msg) { update(db:, registry:, model:, msg:) },
    view: view,
    options: [
      component.on_attribute_change("path", fn(v) { Ok(PathChanged(v)) }),
      component.open_shadow_root(True),
      component.adopt_styles(True),
    ],
  )
}

/// Render the admin shell synchronously for the HTTP fallback document.
///
/// The caller is responsible for checking authorization before rendering this
/// mount. Keeping auth outside this module makes the mount easier to read:
/// every route here assumes the user is allowed to see admin UI.
pub fn ssr_view(
  db db: sqlight.Connection,
  path path: String,
) -> element.Element(Message) {
  admin.parse_path(path)
  |> load_route(db:, route: _)
  |> view
}

//
// Component Lifecycle
//

// Initialize from the path written into the admin custom element. The generated
// route module decides whether this is the score desk or a mount-local 404.
fn init(
  db db: sqlight.Connection,
  registry registry: Registry,
  initial_path initial_path: String,
) -> #(Model, Effect(Message)) {
  let route = admin.parse_path(initial_path)
  let model = load_route(db:, route:)
  let sub_effect = subscribe_effect(registry:, route:)
  #(model, sub_effect)
}

// Handle the admin mount's live behavior: route changes, game broadcasts, and
// score desk updates that may publish new broadcasts.
fn update(
  db db: sqlight.Connection,
  registry registry: Registry,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    PathChanged(path) -> #(
      load_route(db:, route: admin.parse_path(path)),
      effect.none(),
    )

    BroadcastReceived(broadcast) -> {
      case model.current_page {
        AdminGamesPage(page_model) -> {
          let #(new_model, _) =
            games_page.handle_broadcast(page_model, broadcast)
          #(
            Model(..model, current_page: AdminGamesPage(new_model)),
            effect.none(),
          )
        }
        AdminNotFoundPage -> #(model, effect.none())
      }
    }

    AdminGamesMsg(inner) -> {
      case model.current_page {
        AdminGamesPage(page_model) -> {
          let #(new_model, page_effect) =
            games_page.update(db, page_model, inner)
          publish_if_mutation(registry:, msg: inner, old_model: page_model)
          #(
            Model(..model, current_page: AdminGamesPage(new_model)),
            effect.map(page_effect, AdminGamesMsg),
          )
        }
        AdminNotFoundPage -> #(model, effect.none())
      }
    }
  }
}

//
// Shell Rendering
//

// Explain the current admin route in the demo UI. The text is intentionally
// explicit because this app doubles as documentation for the architecture.
fn explainer(route: Route) -> element.Element(Message) {
  case route {
    AdminHome ->
      ui.page_explainer("What this page exercises", [
        "Route: the admin homepage is declared by home_.gleam at "
          <> home_page.path
          <> " and renders the score desk entry point.",
        "Load: the score desk loads editable games and team lookup data from SQLite.",
        "Mutations: score and final-state changes run on the server and return updated admin models.",
        "Broadcast: successful mutations publish game events to public pages and other admin tabs.",
        "Fanout: open score desks subscribe to all games so another tab patches the same cards.",
      ])
    AdminGames ->
      ui.page_explainer("What this page exercises", [
        "Route: the admin server component mounts at /admin/games after the session cookie is accepted.",
        "Load: the score desk loads editable games and team lookup data from SQLite.",
        "Mutations: score and final-state changes run on the server and return updated admin models.",
        "Broadcast: successful mutations publish game events to public pages and other admin tabs.",
        "Fanout: open score desks subscribe to all games so another tab patches the same cards.",
      ])
    NotFound ->
      ui.page_explainer("What this page exercises", [
        "Route: unmatched admin paths and "
          <> not_found_page.path
          <> " render the Not Found state inside the admin mount.",
        "Load: no admin data is queried for this state.",
        "Live updates: no broadcast subscription is needed for this state.",
      ])
  }
}

// Render the shared admin shell around the active page. The shell stays stable
// while path changes swap the page model underneath it.
fn view(model: Model) -> element.Element(Message) {
  html.div([attribute.class("scoreboard-app admin-shell")], [
    html.header([attribute.class("topbar")], [
      html.div([attribute.class("brand")], [
        html.span([attribute.class("brand-mark")], [html.text("S")]),
        html.div([], [
          html.strong([], [html.text("Scoreboard")]),
          html.p([attribute.class("muted")], [html.text("Admin score desk")]),
        ]),
      ]),
      html.nav([attribute.class("nav")], [
        ui.nav_link("/games", "Games", False),
        ui.nav_link("/standings", "Standings", False),
        ui.nav_link(admin.admin_games_path(), "Admin", True),
        ui.sign_out_button(),
        ui.theme_switch(),
      ]),
    ]),
    case model.current_page {
      AdminGamesPage(page_model) -> {
        html.div([], [
          explainer(model.current_route),
          element.map(games_page.view(page_model), AdminGamesMsg),
        ])
      }
      AdminNotFoundPage ->
        html.div([], [
          explainer(NotFound),
          ui.not_found_view(),
        ])
    },
  ])
}

//
// Broadcast
//

// Subscribe score desk routes to all game updates. The not-found route does not
// display live game state, so it does not need a listener.
fn subscribe_effect(
  registry registry: Registry,
  route route: Route,
) -> Effect(Message) {
  case route {
    AdminHome | AdminGames ->
      server_component.select(fn(_dispatch, subject) {
        broadcast.subscribe(registry:, subject:, subscriptions: [
          broadcast.AllGames,
        ])
        process.new_selector()
        |> process.select(for: subject)
        |> process.map_selector(fn(b) { BroadcastReceived(b) })
        |> fn(sel) { sel }
      })
    NotFound -> effect.none()
  }
}

//
// Route Loading
//

// Load the page model selected by the generated admin route. `AdminHome` and
// `AdminGames` share the score desk workflow while remaining distinct routes.
fn load_route(db db: sqlight.Connection, route route: Route) -> Model {
  case route {
    AdminHome | AdminGames ->
      Model(
        current_page: AdminGamesPage(games_page.initial_model(db)),
        current_route: route,
      )
    NotFound -> Model(current_page: AdminNotFoundPage, current_route: NotFound)
  }
}

//
// Mutation Fanout
//

// Publish live-game updates after admin mutations. The admin page owns the
// database write; this mount owns telling the rest of the running app that the
// game changed.
fn publish_if_mutation(
  registry registry: Registry,
  msg msg: games_page.Message,
  old_model old_model: games_page.Model,
) -> Nil {
  let teams = case old_model {
    games_page.Loaded(data) -> data.teams
    _ -> []
  }
  case msg {
    games_page.ScoreUpdated(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameUpdated(game: games_page.admin_game_to_live(
          game,
          teams,
        )),
      )
    games_page.GameFinalized(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameUpdated(game: games_page.admin_game_to_live(
          game,
          teams,
        )),
      )
    _ -> Nil
  }
}
