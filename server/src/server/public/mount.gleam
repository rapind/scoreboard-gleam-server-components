//// Public server-component mount.
////
//// A mount is the glue between generated routes and page modules. The generated
//// route tells us which page should be active, each page module owns its own
//// model and update logic, and this module owns everything shared by the public
//// section: the shell, nav, path changes, and broadcast subscriptions.
////
//// This is intentionally thicker than a single page module. It is the place
//// where readers can see how a server component keeps one long-lived runtime
//// alive while the browser URL moves between pages.

import generated/routes/public.{
  type Route, Games, GamesId, Home, NotFound, SignIn, Standings, TeamsSlug,
}
import gleam/erlang/process
import gleam/int
import gleam/option.{type Option, None, Some}
import lustre
import lustre/attribute
import lustre/component
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/server_component
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type Registry,
}
import server/public/pages/games as games_page
import server/public/pages/games/id_ as game_detail_page
import server/public/pages/home_ as home_page
import server/public/pages/not_found_ as not_found_page
import server/public/pages/sign_in as sign_in_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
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
    current_page: Page,
    current_route: Route,
    sub_subject: SubSubject,
    can_access_admin: Bool,
  )
}

/// The page model currently owned by this mount.
///
/// Each variant wraps the model from a page module. The mount does not reach
/// into those models; it only delegates messages and renders the selected page.
pub type Page {
  GamesPage(model: games_page.Model)
  GameDetailPage(model: game_detail_page.Model)
  SignInPage(model: sign_in_page.Model)
  StandingsPage(model: standings_page.Model)
  TeamPage(model: team_page.Model)
  NotFoundPage
}

/// Messages handled by the public mount.
///
/// `PathChanged` comes from the server component attribute watcher,
/// `BroadcastReceived` comes from the registry subscription, and the `*PageMsg`
/// variants are lifted from child page modules.
pub type Message {
  PathChanged(path: String)
  BroadcastReceived(broadcast: Broadcast)
  StoreSubject(subject: process.Subject(Broadcast))
  GamesPageMsg(msg: games_page.Message)
  GameDetailPageMsg(msg: game_detail_page.Message)
  SignInPageMsg(msg: sign_in_page.Message)
  StandingsPageMsg(msg: standings_page.Message)
  TeamPageMsg(msg: team_page.Message)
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
/// the generated route parser and route loading rules. That keeps the first HTML
/// response and the hydrated component from disagreeing about which page is
/// active.
pub fn ssr_view(
  db db: Connection,
  path path: String,
  can_access_admin can_access_admin: Bool,
) -> Element(Message) {
  let route = public.parse_path(path)
  load_route_sync(db:, route:, raw_path: path, can_access_admin:)
  |> view
}

//
// Component Lifecycle
//

// Initialize from the same path the HTTP layer wrote into the custom element.
// We load synchronously first so the fallback HTML is meaningful, then register
// route-level subscriptions for live updates.
fn init(
  db db: Connection,
  registry registry: Registry,
  initial_path initial_path: String,
  can_access_admin can_access_admin: Bool,
) -> #(Model, Effect(Message)) {
  let route = public.parse_path(initial_path)
  let model =
    load_route_sync(db:, route:, raw_path: initial_path, can_access_admin:)
  let sub_effect = subscribe_effect(registry:, route:)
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
    BroadcastReceived(broadcast) ->
      handle_broadcast_for_page(db:, model:, broadcast:)

    StoreSubject(subject) -> {
      let subscriptions = page_subscriptions(model.current_page)
      case subscriptions {
        [] -> Nil
        _ -> broadcast.subscribe(registry:, subject:, subscriptions:)
      }
      #(Model(..model, sub_subject: Some(subject)), effect.none())
    }

    PathChanged(path) -> {
      let route = public.parse_path(path)
      let #(new_model, page_effect) =
        load_route(
          db:,
          route:,
          raw_path: path,
          can_access_admin: model.can_access_admin,
        )
      // A path change should not create a second server component subscription.
      // We reuse the stored subject and replace its broadcast interests.
      case model.sub_subject {
        Some(sub) ->
          broadcast.subscribe(
            registry:,
            subject: sub,
            subscriptions: route_subscriptions(route),
          )
        None -> Nil
      }
      #(Model(..new_model, sub_subject: model.sub_subject), page_effect)
    }

    GamesPageMsg(inner) ->
      case model.current_page {
        GamesPage(page_model) -> {
          let #(new_model, effect) = games_page.update(page_model, inner)
          #(
            Model(..model, current_page: GamesPage(new_model)),
            effect.map(effect, GamesPageMsg),
          )
        }
        _ -> #(model, effect.none())
      }

    GameDetailPageMsg(inner) ->
      case model.current_page {
        GameDetailPage(page_model) -> {
          let #(new_model, effect) = game_detail_page.update(page_model, inner)
          case model.sub_subject {
            Some(sub) ->
              broadcast.subscribe(
                registry:,
                subject: sub,
                subscriptions: game_detail_page.subscriptions(new_model),
              )
            None -> Nil
          }
          #(
            Model(..model, current_page: GameDetailPage(new_model)),
            effect.map(effect, GameDetailPageMsg),
          )
        }
        _ -> #(model, effect.none())
      }

    SignInPageMsg(inner) ->
      case model.current_page {
        SignInPage(page_model) -> {
          let #(new_model, effect) = sign_in_page.update(page_model, inner)
          #(
            Model(..model, current_page: SignInPage(new_model)),
            effect.map(effect, SignInPageMsg),
          )
        }
        _ -> #(model, effect.none())
      }

    StandingsPageMsg(inner) ->
      case model.current_page {
        StandingsPage(page_model) -> {
          let #(new_model, effect) = standings_page.update(page_model, inner)
          #(
            Model(..model, current_page: StandingsPage(new_model)),
            effect.map(effect, StandingsPageMsg),
          )
        }
        _ -> #(model, effect.none())
      }

    TeamPageMsg(inner) ->
      case model.current_page {
        TeamPage(page_model) -> {
          let #(new_model, effect) = team_page.update(page_model, inner)
          case model.sub_subject {
            Some(sub) ->
              broadcast.subscribe(
                registry:,
                subject: sub,
                subscriptions: team_page.subscriptions(new_model),
              )
            None -> Nil
          }
          #(
            Model(..model, current_page: TeamPage(new_model)),
            effect.map(effect, TeamPageMsg),
          )
        }
        _ -> #(model, effect.none())
      }
  }
}

//
// Shell Rendering
//

// `/` and `/games` are different routes, but this app intentionally presents
// them as the same games section. Keeping that rule here avoids pretending in
// generated code that `Home` and `Games` are aliases.
fn is_games_route(route: Route) -> Bool {
  case route {
    Home | Games | GamesId(_) -> True
    _ -> False
  }
}

// Explain the current route in the demo UI. These notes are part of the example
// app, so they call out the boundary each route is exercising.
fn explainer(route: Route) -> Element(Message) {
  case route {
    Home ->
      ui.page_explainer("What this page exercises", [
        "Route: the public homepage is declared by home_.gleam at "
          <> home_page.path
          <> " and renders the games entry point.",
        "Load: the first render loads the game list from SQLite through the server-side model.",
        "Live updates: the page subscribes to every game broadcast and patches cards when scores change.",
        "Navigation: team and detail links stay inside the same WebSocket-backed public mount.",
      ])
    Games ->
      ui.page_explainer("What this page exercises", [
        "Route: the public server component mounts at /games and keeps its path in sync with browser navigation.",
        "Load: the first render loads the game list from SQLite through the server-side model.",
        "Live updates: the page subscribes to every game broadcast and patches cards when scores change.",
        "Navigation: team and detail links stay inside the same WebSocket-backed public mount.",
      ])
    GamesId(id) ->
      ui.page_explainer("What this page exercises", [
        "Route: the public mount parses game id " <> id <> " from /games/:id.",
        "Load: the server component loads the selected game detail from SQLite.",
        "Live updates: the route subscribes to this game before the load finishes, then refines the subscription after the model is loaded.",
        "Render: score and status changes patch the open detail view without a page reload.",
      ])
    Standings ->
      ui.page_explainer("What this page exercises", [
        "Route: the public server component serves /standings inside the shared public shell.",
        "Load: standings are calculated from SQLite on the server when the route loads.",
        "Live updates: any game broadcast causes the standings model to reload from the database.",
        "Aggregates: wins, losses, points for, and points against stay consistent with finalized game state.",
      ])
    TeamsSlug(slug) ->
      ui.page_explainer("What this page exercises", [
        "Route: the public mount uses team slug "
          <> slug
          <> " from /teams/:slug.",
        "Load: the server component loads the team record and recent games from SQLite.",
        "Live updates: the route subscribes by team slug while loading, then by team code once the team is known.",
        "Render: game cards patch immediately, and aggregate team stats reload from the database.",
      ])
    SignIn ->
      ui.page_explainer("What this page exercises", [
        "Route: /sign_in is a public server-component page wrapped in the same public shell.",
        "Form: sign-in submits through a normal HTTP POST instead of a WebSocket message.",
        "Session: the server validates the demo code, sets the encrypted session cookie, then redirects to /admin/games.",
        "Theme: the device theme cookie keeps the sign-in form in sync with the rest of the app.",
      ])
    NotFound ->
      ui.page_explainer("What this page exercises", [
        "Route: unmatched public paths and "
          <> not_found_page.path
          <> " render the Not Found state inside the public mount.",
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
          public.games_path(),
          "Games",
          is_games_route(model.current_route),
        ),
        ui.nav_link(
          public.standings_path(),
          "Standings",
          model.current_route == Standings,
        ),
        case model.can_access_admin {
          True -> ui.nav_link("/admin/games", "Admin", False)
          False -> html.text("")
        },
        case model.can_access_admin {
          True -> html.a([attribute.href("/sign_out")], [html.text("Sign Out")])
          False ->
            ui.nav_link(
              public.sign_in_path(),
              "Sign In",
              model.current_route == SignIn,
            )
        },
        ui.theme_switch(),
      ]),
    ]),
    explainer(model.current_route),
    case model.current_page {
      GamesPage(page_model) ->
        games_page.view(page_model)
        |> element.map(GamesPageMsg)

      GameDetailPage(page_model) ->
        game_detail_page.view(page_model)
        |> element.map(GameDetailPageMsg)

      SignInPage(page_model) ->
        sign_in_page.view(page_model)
        |> element.map(SignInPageMsg)

      StandingsPage(page_model) ->
        standings_page.view(page_model)
        |> element.map(StandingsPageMsg)

      TeamPage(page_model) ->
        team_page.view(page_model)
        |> element.map(TeamPageMsg)

      NotFoundPage -> ui.not_found_view()
    },
  ])
}

//
// Broadcast
//

// Ask a loaded page model what it wants to hear about. This is more precise than
// route-level subscriptions once the page has finished loading, because a team
// page can subscribe by team code after the slug has been resolved.
fn page_subscriptions(page: Page) -> List(BroadcastSubscription) {
  case page {
    GamesPage(model) -> games_page.subscriptions(model)
    GameDetailPage(model) -> game_detail_page.subscriptions(model)
    StandingsPage(model) -> standings_page.subscriptions(model)
    TeamPage(model) -> team_page.subscriptions(model)
    _ -> []
  }
}

// Apply a broadcast to the active page. Some pages can patch themselves from the
// broadcast payload; pages with aggregate data reload from the database so their
// derived state stays correct.
fn handle_broadcast_for_page(
  db db: Connection,
  model model: Model,
  broadcast broadcast: Broadcast,
) -> #(Model, Effect(Message)) {
  case model.current_page {
    GamesPage(page_model) -> {
      let #(new_model, _eff) =
        games_page.handle_broadcast(page_model, broadcast)
      #(Model(..model, current_page: GamesPage(new_model)), effect.none())
    }
    GameDetailPage(page_model) -> {
      let #(new_model, _eff) =
        game_detail_page.handle_broadcast(page_model, broadcast)
      #(Model(..model, current_page: GameDetailPage(new_model)), effect.none())
    }
    StandingsPage(_page_model) -> {
      let reload_effect =
        standings_page.reload(db)
        |> effect.map(fn(msg) { StandingsPageMsg(msg) })
      #(
        Model(..model, current_page: StandingsPage(standings_page.Loading)),
        reload_effect,
      )
    }
    TeamPage(page_model) -> {
      let #(new_model, _eff) = team_page.handle_broadcast(page_model, broadcast)
      let reload_effect = case page_model {
        team_page.Loaded(team:, ..) ->
          team_page.reload(db:, slug: team.slug)
          |> effect.map(TeamPageMsg)
        _ -> effect.none()
      }
      #(Model(..model, current_page: TeamPage(new_model)), reload_effect)
    }
    _ -> #(model, effect.none())
  }
}

// Choose useful subscriptions from the route before the page model has finished
// loading. This prevents missed updates during the gap between route selection
// and page-specific data loading.
fn route_subscriptions(route: Route) -> List(BroadcastSubscription) {
  case route {
    Home | Games | Standings -> [broadcast.AllGames]
    GamesId(id) ->
      case int.parse(id) {
        Ok(game_id) -> [broadcast.ExactGame(id: game_id)]
        Error(Nil) -> []
      }
    TeamsSlug(slug) -> [broadcast.TeamSlug(slug: slug)]
    SignIn | NotFound -> []
  }
}

// Register one long-lived process subject with the broadcast registry. Later
// navigations update what this subject subscribes to instead of opening a new
// listener for every route.
fn subscribe_effect(
  registry registry: Registry,
  route route: Route,
) -> Effect(Message) {
  let subscriptions = route_subscriptions(route)
  server_component.select(fn(dispatch, subject) {
    // Route facts are available immediately. Some page models start in Loading,
    // so they cannot yet express their final subscription shape.
    broadcast.subscribe(registry:, subject:, subscriptions:)
    dispatch(StoreSubject(subject))
    process.new_selector()
    |> process.select(for: subject)
    |> process.map_selector(fn(b) { BroadcastReceived(b) })
    |> fn(sel) { sel }
  })
}

//
// Route loading
//

// Load a route during live navigation. Async pages return an effect that will
// send their page message back through the mount once data is ready.
fn load_route(
  db db: Connection,
  route route: Route,
  raw_path raw_path: String,
  can_access_admin can_access_admin: Bool,
) -> #(Model, Effect(Message)) {
  case route {
    Home | Games -> {
      let #(page_model, effect) = games_page.init(db)
      #(
        Model(
          current_page: GamesPage(page_model),
          current_route: route,
          sub_subject: None,
          can_access_admin:,
        ),
        effect.map(effect, GamesPageMsg),
      )
    }

    GamesId(id) -> {
      let #(page_model, effect) = game_detail_page.init(db:, id:)
      #(
        Model(
          current_page: GameDetailPage(page_model),
          current_route: route,
          sub_subject: None,
          can_access_admin:,
        ),
        effect.map(effect, GameDetailPageMsg),
      )
    }

    SignIn -> {
      let #(page_model, effect) = sign_in_page.init(db, raw_path)
      #(
        Model(
          current_page: SignInPage(page_model),
          current_route: route,
          sub_subject: None,
          can_access_admin:,
        ),
        effect.map(effect, SignInPageMsg),
      )
    }

    Standings -> {
      let #(page_model, effect) = standings_page.init(db)
      #(
        Model(
          current_page: StandingsPage(page_model),
          current_route: route,
          sub_subject: None,
          can_access_admin:,
        ),
        effect.map(effect, StandingsPageMsg),
      )
    }

    TeamsSlug(slug) -> {
      let #(page_model, effect) = team_page.init(db:, slug:)
      #(
        Model(
          current_page: TeamPage(page_model),
          current_route: route,
          sub_subject: None,
          can_access_admin:,
        ),
        effect.map(effect, TeamPageMsg),
      )
    }

    NotFound -> #(
      Model(
        current_page: NotFoundPage,
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      ),
      effect.none(),
    )
  }
}

// Load a route for SSR. The fallback document cannot wait for Lustre effects, so
// each page exposes a synchronous initial model for server rendering.
fn load_route_sync(
  db db: Connection,
  route route: Route,
  raw_path raw_path: String,
  can_access_admin can_access_admin: Bool,
) -> Model {
  case route {
    Home | Games ->
      Model(
        current_page: GamesPage(games_page.initial_model(db)),
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      )

    GamesId(id) ->
      Model(
        current_page: GameDetailPage(game_detail_page.initial_model(db:, id:)),
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      )

    SignIn -> {
      let #(page_model, _effect) = sign_in_page.init(db, raw_path)
      Model(
        current_page: SignInPage(page_model),
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      )
    }

    Standings ->
      Model(
        current_page: StandingsPage(standings_page.initial_model(db)),
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      )

    TeamsSlug(slug) ->
      Model(
        current_page: TeamPage(team_page.initial_model(db:, slug:)),
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      )

    NotFound ->
      Model(
        current_page: NotFoundPage,
        current_route: route,
        sub_subject: None,
        can_access_admin:,
      )
  }
}
