//// Admin server-component mount.
////
//// This mount starts after the HTTP layer has already checked the admin
//// session. From this point on the module can focus on admin runtime wiring:
//// generated routes parse the URL, generated page glue chooses the active page,
//// page modules own page state, and this mount owns the shared admin shell plus
//// broadcast fanout.
////
//// The admin tree is deliberately shaped like the public tree. `/admin` and
//// `/admin/games` are distinct routes, but both render the score desk workflow.
//// That teaches the route rule without hiding it behind a generated alias.

import generated/proute/admin/pages
import generated/proute/admin/routes
import gleam/option.{None}
import lustre
import lustre/attribute
import lustre/component
import lustre/effect.{type Effect}
import lustre/element
import lustre/element/html
import server/broadcast.{type Broadcast, type Registry}
import server/runtime/server_component_broadcast
import server/ui
import sqlight

/// State for the whole admin mount.
///
/// The page model tells us what to render. The route tells us why that page is
/// active, which matters for explanations, active nav, and routes like
/// `AdminHome | AdminGames` that share one workflow.
pub type Model {
  Model(current_page: pages.Page, current_route: routes.Route)
}

/// Messages handled by the admin mount.
///
/// Path changes come from browser navigation, broadcasts come from score changes
/// in any tab, and `PageMsg` carries generated child page messages.
pub type Message {
  PathChanged(path: String)
  BroadcastReceived(broadcast: Broadcast)
  PageMsg(msg: pages.Message)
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
  pages.load_path(db:, raw_path: path)
  |> initial_model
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
  let loaded = pages.load_path(db:, raw_path: initial_path)
  let model = initial_model(loaded)
  let sub_effect =
    subscribe_effect(registry:, subscriptions: loaded.subscriptions)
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
      pages.load_path(db:, raw_path: path) |> initial_model,
      effect.none(),
    )

    BroadcastReceived(broadcast) -> {
      let #(page, page_effect) =
        pages.handle_broadcast(page: model.current_page, broadcast:)
      #(Model(..model, current_page: page), effect.map(page_effect, PageMsg))
    }

    PageMsg(inner) -> {
      let #(page, page_effect) =
        pages.update(db:, registry:, page: model.current_page, message: inner)
      #(Model(..model, current_page: page), effect.map(page_effect, PageMsg))
    }
  }
}

//
// Shell Rendering
//

// Explain the current admin route in the demo UI. The text is intentionally
// explicit because this app doubles as documentation for the architecture.
fn explainer(route: routes.Route) -> element.Element(Message) {
  case route {
    routes.AdminHome ->
      ui.page_explainer("What this page exercises", [
        "Route: the admin homepage is declared by home_.gleam and renders the score desk entry point.",
        "Load: the score desk loads editable games and team lookup data from SQLite.",
        "Mutations: score and final-state changes run on the server and return updated admin models.",
        "Broadcast: successful mutations publish game events to public pages and other admin tabs.",
        "Fanout: open score desks subscribe to all games so another tab patches the same cards.",
      ])
    routes.AdminGames ->
      ui.page_explainer("What this page exercises", [
        "Route: the admin server component mounts at /admin/games after the session cookie is accepted.",
        "Load: the score desk loads editable games and team lookup data from SQLite.",
        "Mutations: score and final-state changes run on the server and return updated admin models.",
        "Broadcast: successful mutations publish game events to public pages and other admin tabs.",
        "Fanout: open score desks subscribe to all games so another tab patches the same cards.",
      ])
    routes.NotFound ->
      ui.page_explainer("What this page exercises", [
        "Route: unmatched admin paths and the canonical not-found path render the Not Found state inside the admin mount.",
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
        ui.nav_link(routes.admin_games_path(), "Admin", True),
        ui.sign_out_button(),
        ui.theme_switch(),
      ]),
    ]),
    html.div([], [
      explainer(model.current_route),
      element.map(pages.view(model.current_page), PageMsg),
    ]),
  ])
}

//
// Broadcast
//

// Subscribe score desk routes to all game updates. The not-found route does not
// display live game state, so it does not need a listener.
fn subscribe_effect(
  registry registry: Registry,
  subscriptions subscriptions: List(broadcast.BroadcastSubscription),
) -> Effect(Message) {
  server_component_broadcast.subscribe_effect(
    registry:,
    subscriptions:,
    on_subject: fn(_subject) { None },
    on_broadcast: BroadcastReceived,
  )
}

//
// Route Loading
//

// Adapt generated page loading into the admin mount model. The generated module
// owns route parsing and page selection; this mount owns the shell model.
fn initial_model(loaded: pages.PathLoad) -> Model {
  Model(current_page: loaded.page, current_route: loaded.route)
}
