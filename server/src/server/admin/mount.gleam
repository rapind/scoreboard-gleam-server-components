//// Admin server-component mount.
////
//// This mount starts after the HTTP layer has already checked the admin
//// session. From this point on the module can focus on admin runtime wiring:
//// generated routes parse the URL, generated page glue wraps page models and
//// messages, page modules own page state, and this mount owns loading, the
//// shared admin shell, broadcast subscriptions, mutations, and broadcast
//// fanout.
////
//// The admin tree is deliberately shaped like the public tree. `/admin` and
//// `/admin/games` are distinct routes, but both render the score desk workflow.
//// That teaches the route rule without hiding it behind a generated alias.

import generated/proute/admin/page_input
import generated/proute/admin/pages
import generated/proute/admin/routes
import gleam/erlang/process
import gleam/option.{type Option, None, Some}
import gleam/string
import gleam/uri
import lustre
import lustre/attribute
import lustre/component
import lustre/effect.{type Effect}
import lustre/element
import lustre/element/html
import server/admin/broadcasts
import server/admin/subscriptions
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type Registry,
}
import server/runtime/server_component_broadcast
import server/ui
import sqlight

/// State for the whole admin mount.
///
/// The page model tells us what to render. The route tells us why that page is
/// active, which matters for explanations, active nav, and routes like
/// `AdminHome | AdminGames` that share one workflow.
pub type Model {
  Model(
    current_page: pages.Page,
    current_route: routes.Route,
    sub_subject: Option(process.Subject(Broadcast)),
  )
}

/// Messages handled by the admin mount.
///
/// Path changes come from browser navigation, broadcasts come from score changes
/// in any tab, and `PageMsg` carries generated child page messages.
pub type Message {
  PathChanged(path: String)
  BroadcastReceived(broadcast: Broadcast)
  StoreSubject(subject: process.Subject(Broadcast))
  RuntimeClosed
  PageMsg(msg: pages.Message)
}

type PathLoad {
  PathLoad(
    route: routes.Route,
    page: pages.Page,
    effect: Effect(pages.Message),
    subscriptions: List(BroadcastSubscription),
  )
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
  authorized_app(db:, registry:, authorize: fn() { True })
}

pub fn authorized_app(
  db db: sqlight.Connection,
  registry registry: Registry,
  authorize authorize: fn() -> Bool,
) -> lustre.App(String, Model, Message) {
  lustre.component(
    init: fn(p) { init(db:, registry:, initial_path: p) },
    update: fn(model, msg) { update(db:, registry:, authorize:, model:, msg:) },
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
  load_path(db:, raw_path: path)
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
  let loaded = load_path(db:, raw_path: initial_path)
  let model = initial_model(loaded)
  let sub_effect =
    subscribe_effect(registry:, subscriptions: loaded.subscriptions)
  #(model, sub_effect)
}

// Handle the admin mount's runtime behavior: route changes, incoming game
// broadcasts, and score desk updates that may publish new broadcasts.
fn update(
  db db: sqlight.Connection,
  registry registry: Registry,
  authorize authorize: fn() -> Bool,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    StoreSubject(subject) -> {
      broadcast.replace_subscriptions(
        registry:,
        subject: Some(subject),
        subscriptions: subscriptions.route_subscriptions(model.current_route),
      )
      #(Model(..model, sub_subject: Some(subject)), effect.none())
    }

    RuntimeClosed -> close_runtime(registry:, model:)

    _ ->
      case authorize() {
        True -> update_authorized(db:, registry:, model:, msg:)
        False -> close_runtime(registry:, model:)
      }
  }
}

fn update_authorized(
  db db: sqlight.Connection,
  registry registry: Registry,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    PathChanged(path) -> {
      // Admin navigation uses the same generated route and page glue as public
      // navigation. Authorization stays outside this mount.
      let loaded = load_path(db:, raw_path: path)
      broadcast.replace_subscriptions(
        registry:,
        subject: model.sub_subject,
        subscriptions: loaded.subscriptions,
      )
      #(
        Model(
          current_page: loaded.page,
          current_route: loaded.route,
          sub_subject: model.sub_subject,
        ),
        effect.map(loaded.effect, fn(msg) { PageMsg(msg) }),
      )
    }

    BroadcastReceived(broadcast) -> {
      // This is receive-side broadcast policy: apply incoming game updates to
      // the active admin page.
      let #(page, page_effect) =
        subscriptions.handle_broadcast(page: model.current_page, broadcast:)
      #(
        Model(..model, current_page: page),
        effect.map(page_effect, fn(msg) { PageMsg(msg) }),
      )
    }

    PageMsg(inner) -> {
      // The page owns the mutation. After it returns, push-side broadcast policy
      // decides whether that page message should fan out to other mounts.
      let #(page, page_effect) =
        pages.update(
          page_shared_state: db,
          page: model.current_page,
          message: inner,
        )
      broadcasts.publish_if_mutation(
        registry:,
        page: model.current_page,
        msg: inner,
      )
      #(
        Model(..model, current_page: page),
        effect.map(page_effect, fn(msg) { PageMsg(msg) }),
      )
    }

    StoreSubject(_) | RuntimeClosed -> #(model, effect.none())
  }
}

fn close_runtime(
  registry registry: Registry,
  model model: Model,
) -> #(Model, Effect(Message)) {
  broadcast.replace_subscriptions(
    registry:,
    subject: model.sub_subject,
    subscriptions: [],
  )
  #(Model(..model, sub_subject: None), effect.none())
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
// Subscriptions
//

// Subscribe score desk routes to all game updates. The not-found route does not
// display live game state, so it does not need a listener.
fn subscribe_effect(
  registry registry: Registry,
  subscriptions subscriptions: List(BroadcastSubscription),
) -> Effect(Message) {
  server_component_broadcast.subscribe_effect(
    registry:,
    subscriptions:,
    on_subject: fn(subject) { Some(StoreSubject(subject)) },
    on_broadcast: BroadcastReceived,
  )
}

//
// Route Loading
//

// Adapt app-owned page loading into the admin mount model. The generated route
// type and page union give this code stable vocabulary; this mount owns loading
// and the shell model.
fn initial_model(loaded: PathLoad) -> Model {
  Model(
    current_page: loaded.page,
    current_route: loaded.route,
    sub_subject: None,
  )
}

fn load_path(db db: sqlight.Connection, raw_path raw_path: String) -> PathLoad {
  let route = routes.parse_path(raw_path)
  let query_params = parse_query_params(raw_path)
  let #(_loading_page, page_effect) =
    pages.load(page_shared_state: db, query_params:, route:)
  PathLoad(
    route:,
    page: pages.initial_page(page_shared_state: db, query_params:, route:),
    effect: page_effect,
    subscriptions: subscriptions.route_subscriptions(route),
  )
}

fn parse_query_params(raw_path: String) -> page_input.QueryParams {
  // The mount owns raw path handling. Pages receive the structured query bag
  // through generated page dispatch.
  let without_fragment = case string.split(raw_path, "#") {
    [path, ..] -> path
    [] -> raw_path
  }
  case string.split(without_fragment, "?") {
    [_, query] ->
      case uri.parse_query(query) {
        Ok(values) -> page_input.QueryParams(values)
        Error(Nil) -> page_input.empty_query_params()
      }
    _ -> page_input.empty_query_params()
  }
}
