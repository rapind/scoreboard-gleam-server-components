//// Public server-component mount.
////
//// A mount is the glue between generated Proute modules and the Lustre runtime.
//// Generated routes parse the URL, generated page glue wraps page models and
//// messages, each page module owns its own state, and this module owns
//// everything runtime-specific for the public section: the shell, nav, path
//// changes, broadcast subscriptions, and subscription subject lifecycle.
////
//// The page-specific repetition lives in `generated/proute/public/pages.gleam`.
//// This file shows the part that stays hand-written: how a server component
//// keeps one long-lived runtime alive while the browser URL moves between pages.

import generated/proute/public/page_input
import generated/proute/public/pages
import generated/proute/public/routes
import gleam/erlang/process
import gleam/option.{type Option, None, Some}
import gleam/string
import gleam/uri
import lustre
import lustre/attribute
import lustre/component
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type Registry,
}
import server/public/subscriptions
import server/runtime/server_component_broadcast
import server/ui
import sqlight.{type Connection}

type SubSubject =
  Option(process.Subject(Broadcast))

/// State for the whole public mount.
///
/// `current_route` is kept even though `current_page` also tells us what is on
/// screen. The route carries URL-level meaning, such as whether the games page
/// came from `/` or `/games`, while the page model carries rendering state.
///
/// `sub_subject` is the process subject registered with the broadcast registry.
/// Keeping it in the model lets path changes update subscriptions without
/// tearing down the server component.
pub type Model {
  Model(
    current_page: pages.Page,
    current_route: routes.Route,
    sub_subject: SubSubject,
    can_access_admin: Bool,
  )
}

/// Messages handled by the public mount.
///
/// `PathChanged` comes from the server component attribute watcher,
/// `BroadcastReceived` comes from the registry subscription, and `PageMsg`
/// carries generated child page messages.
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

type SyncPathLoad {
  SyncPathLoad(route: routes.Route, page: pages.Page)
}

//
// Entry Points
//

/// Build the public Lustre server-component app.
///
/// The `path` attribute on the custom element is the source of truth for which
/// route to load. When client-side navigation changes that attribute, Lustre
/// sends `PathChanged` back through this app.
pub fn app(
  db db: Connection,
  registry registry: Registry,
  can_access_admin can_access_admin: Bool,
) -> lustre.App(String, Model, Message) {
  lustre.component(
    init: fn(p) { init(db:, registry:, initial_path: p, can_access_admin:) },
    update: fn(model, msg) { update(db:, registry:, model:, msg:) },
    view: view,
    options: [
      component.on_attribute_change("path", fn(v) { Ok(PathChanged(v)) }),
      component.open_shadow_root(True),
      component.adopt_styles(True),
    ],
  )
}

/// Render the public shell synchronously for the HTTP fallback document.
///
/// WebSocket hydration starts from the same path, so SSR and live routing share
/// the generated route parser and app-owned loading rules. That keeps the first
/// HTML response and the hydrated component from disagreeing about which page is
/// active.
pub fn ssr_view(
  db db: Connection,
  path path: String,
  can_access_admin can_access_admin: Bool,
) -> Element(Message) {
  load_path_sync(db:, raw_path: path)
  |> initial_model(can_access_admin:)
  |> view
}

//
// Component Lifecycle
//

// Initialize from the same path the HTTP layer wrote into the custom element.
// We load synchronously first so the fallback HTML is meaningful, then register
// route-level broadcast subscriptions for incoming score updates.
fn init(
  db db: Connection,
  registry registry: Registry,
  initial_path initial_path: String,
  can_access_admin can_access_admin: Bool,
) -> #(Model, Effect(Message)) {
  let model =
    load_path_sync(db:, raw_path: initial_path)
    |> initial_model(can_access_admin:)
  let sub_effect = subscribe_effect(registry:, route: model.current_route)
  #(model, sub_effect)
}

// Handle the three jobs a mount owns after startup: react to broadcasts, swap
// pages when the URL changes, and delegate child messages to the active page.
fn update(
  db db: Connection,
  registry registry: Registry,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    BroadcastReceived(broadcast) -> {
      // Incoming broadcasts are app policy. Generated page glue cannot know
      // whether a page can patch itself or should reload aggregate data.
      let #(page, page_effect) =
        subscriptions.handle_broadcast(
          db:,
          page: model.current_page,
          broadcast:,
        )
      #(
        Model(..model, current_page: page),
        effect.map(page_effect, fn(msg) { PageMsg(msg) }),
      )
    }

    StoreSubject(subject) -> {
      // Once the runtime gives us a subject, refine from route-level
      // subscriptions to the loaded page model's subscriptions.
      broadcast.replace_subscriptions(
        registry:,
        subject: Some(subject),
        subscriptions: subscriptions.subscriptions(model.current_page),
      )
      #(Model(..model, sub_subject: Some(subject)), effect.none())
    }

    RuntimeClosed -> {
      broadcast.replace_subscriptions(
        registry:,
        subject: model.sub_subject,
        subscriptions: [],
      )
      #(Model(..model, sub_subject: None), effect.none())
    }

    PathChanged(path) -> {
      // The generated route parser chooses the route. The mount owns the
      // runtime work around that route: query parsing, subscriptions, and shell
      // state.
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
          can_access_admin: model.can_access_admin,
        ),
        effect.map(loaded.effect, fn(msg) { PageMsg(msg) }),
      )
    }

    PageMsg(inner) -> {
      // Generated page glue forwards the message to the active page. After the
      // page updates, the mount refreshes subscriptions because the loaded page
      // model may now know more precise broadcast topics.
      let #(page, page_effect) =
        pages.update(page: model.current_page, message: inner)
      broadcast.replace_subscriptions(
        registry:,
        subject: model.sub_subject,
        subscriptions: subscriptions.subscriptions(page),
      )
      #(
        Model(..model, current_page: page),
        effect.map(page_effect, fn(msg) { PageMsg(msg) }),
      )
    }
  }
}

//
// Shell Rendering
//

// `/` and `/games` are different routes, but this app intentionally presents
// them as the same games section. Keeping that rule here avoids pretending in
// generated code that `Home` and `Games` are aliases.
fn is_games_route(route: routes.Route) -> Bool {
  case route {
    routes.Home | routes.Games | routes.GamesId(_) -> True
    _ -> False
  }
}

// Explain the current route in the demo UI. These notes are part of the example
// app, so they call out the boundary each route is exercising.
fn explainer(route: routes.Route) -> Element(Message) {
  case route {
    routes.Home ->
      ui.page_explainer("What this page exercises", [
        "Route: the public homepage is declared by home_.gleam and renders the games entry point.",
        "Load: the first render loads the game list from SQLite through the server-side model.",
        "Live updates: the page subscribes to every game broadcast and patches cards when scores change.",
        "Navigation: team and detail links stay inside the same WebSocket-backed public mount.",
      ])
    routes.Games ->
      ui.page_explainer("What this page exercises", [
        "Route: the public server component mounts at /games and keeps its path in sync with browser navigation.",
        "Load: the first render loads the game list from SQLite through the server-side model.",
        "Live updates: the page subscribes to every game broadcast and patches cards when scores change.",
        "Navigation: team and detail links stay inside the same WebSocket-backed public mount.",
      ])
    routes.GamesId(id) ->
      ui.page_explainer("What this page exercises", [
        "Route: the public mount parses game id " <> id <> " from /games/:id.",
        "Load: the server component loads the selected game detail from SQLite.",
        "Live updates: the route subscribes to this game before the load finishes, then refines the subscription after the model is loaded.",
        "Render: score and status changes patch the open detail view without a page reload.",
      ])
    routes.Standings ->
      ui.page_explainer("What this page exercises", [
        "Route: the public server component serves /standings inside the shared public shell.",
        "Load: standings are calculated from SQLite on the server when the route loads.",
        "Live updates: any game broadcast causes the standings model to reload from the database.",
        "Aggregates: wins, losses, points for, and points against stay consistent with finalized game state.",
      ])
    routes.TeamsSlug(slug) ->
      ui.page_explainer("What this page exercises", [
        "Route: the public mount uses team slug "
          <> slug
          <> " from /teams/:slug.",
        "Load: the server component loads the team record and recent games from SQLite.",
        "Live updates: the route subscribes by team slug while loading, then by team code once the team is known.",
        "Render: game cards patch immediately, and aggregate team stats reload from the database.",
      ])
    routes.SignIn ->
      ui.page_explainer("What this page exercises", [
        "Route: /sign_in is a public server-component page wrapped in the same public shell.",
        "Form: sign-in submits through a normal HTTP POST instead of a WebSocket message.",
        "Session: the server validates the demo code, sets the encrypted session cookie, then redirects to /admin/games.",
        "Theme: the device theme cookie keeps the sign-in form in sync with the rest of the app.",
      ])
    routes.NotFound ->
      ui.page_explainer("What this page exercises", [
        "Route: unmatched public paths and the canonical not-found path render the Not Found state inside the public mount.",
        "Load: no page-specific database query runs.",
        "Live updates: the mount does not keep a broadcast subscription for this state.",
      ])
  }
}

// Render the shared public shell first, then render whichever page model is
// active. This is the same shape a larger app would use for shared navigation,
// session affordances, and layout.
fn view(model: Model) -> Element(Message) {
  html.div([attribute.class("scoreboard-app")], [
    html.header([attribute.class("topbar")], [
      html.div([attribute.class("brand")], [
        html.span([attribute.class("brand-mark")], [html.text("S")]),
        html.div([], [
          html.strong([], [html.text("Scoreboard")]),
          html.p([attribute.class("muted")], [html.text("Public scores")]),
        ]),
      ]),
      html.nav([attribute.class("nav")], [
        ui.nav_link(
          routes.games_path(),
          "Games",
          is_games_route(model.current_route),
        ),
        ui.nav_link(
          routes.standings_path(),
          "Standings",
          model.current_route == routes.Standings,
        ),
        case model.can_access_admin {
          True -> ui.nav_link("/admin/games", "Admin", False)
          False -> html.text("")
        },
        case model.can_access_admin {
          True -> html.a([attribute.href("/sign_out")], [html.text("Sign Out")])
          False ->
            ui.nav_link(
              routes.sign_in_path(),
              "Sign In",
              model.current_route == routes.SignIn,
            )
        },
        ui.theme_switch(),
      ]),
    ]),
    explainer(model.current_route),
    pages.view(model.current_page)
      |> element.map(PageMsg),
  ])
}

//
// Subscriptions
//

// Register one long-lived process subject with the broadcast registry. Later
// navigations update what this subject subscribes to instead of opening a new
// listener for every route.
fn subscribe_effect(
  registry registry: Registry,
  route route: routes.Route,
) -> Effect(Message) {
  // Route facts are available immediately. Some page models start in Loading,
  // so they cannot yet express their final subscription shape.
  server_component_broadcast.subscribe_effect(
    registry:,
    subscriptions: subscriptions.route_subscriptions(route),
    on_subject: fn(subject) { Some(StoreSubject(subject)) },
    on_broadcast: BroadcastReceived,
  )
}

// Adapt app-owned page loading into the public mount model. The generated route
// type and page union give this code stable vocabulary; admin access and the
// missing broadcast subject are shell/runtime state owned by this mount.
fn initial_model(
  loaded loaded: SyncPathLoad,
  can_access_admin can_access_admin: Bool,
) -> Model {
  Model(
    current_page: loaded.page,
    current_route: loaded.route,
    sub_subject: None,
    can_access_admin:,
  )
}

// Route parsing and runtime packaging for live navigation. The generated pages
// module decides which page module to load for each route; this mount adds the
// broadcast subscription facts needed by server components.
fn load_path(db db: Connection, raw_path raw_path: String) -> PathLoad {
  let route = routes.parse_path(raw_path)
  let query_params = parse_query_params(raw_path)
  let #(page, effect) = pages.load(page_shared_state: db, query_params:, route:)
  PathLoad(
    route:,
    page:,
    effect:,
    subscriptions: subscriptions.route_subscriptions(route),
  )
}

fn load_path_sync(
  db db: Connection,
  raw_path raw_path: String,
) -> SyncPathLoad {
  let route = routes.parse_path(raw_path)
  let query_params = parse_query_params(raw_path)
  SyncPathLoad(
    route:,
    page: pages.initial_page(page_shared_state: db, query_params:, route:),
  )
}

fn parse_query_params(raw_path: String) -> page_input.QueryParams {
  // Query params are page input, but raw browser paths are mount/runtime input.
  // The mount parses the raw path once, then generated page glue forwards the
  // structured bag to whichever page is active.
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
