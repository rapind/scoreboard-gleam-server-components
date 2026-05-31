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
import server/public/pages/sign_in as sign_in_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
import server/ui
import sqlight.{type Connection}

type SubSubject =
  Option(process.Subject(Broadcast))

pub type Model {
  Model(
    current_page: Page,
    current_route: Route,
    sub_subject: SubSubject,
    can_access_admin: Bool,
  )
}

pub type Page {
  GamesPage(model: games_page.Model)
  GameDetailPage(model: game_detail_page.Model)
  SignInPage(model: sign_in_page.Model)
  StandingsPage(model: standings_page.Model)
  TeamPage(model: team_page.Model)
  NotFoundPage
}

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
      // Reuse the existing persistent subject; just update registry subscriptions.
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

pub fn ssr_view(
  db db: Connection,
  path path: String,
  can_access_admin can_access_admin: Bool,
) -> Element(Message) {
  let route = public.parse_path(path)
  load_route_sync(db:, route:, raw_path: path, can_access_admin:)
  |> view
}

fn is_games_route(route: Route) -> Bool {
  case route {
    Home | Games | GamesId(_) -> True
    _ -> False
  }
}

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
        "Route: unmatched public paths render the Not Found state inside the public mount.",
        "Load: no page-specific database query runs.",
        "Live updates: the mount does not keep a broadcast subscription for this state.",
      ])
  }
}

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

fn page_subscriptions(page: Page) -> List(BroadcastSubscription) {
  case page {
    GamesPage(model) -> games_page.subscriptions(model)
    GameDetailPage(model) -> game_detail_page.subscriptions(model)
    StandingsPage(model) -> standings_page.subscriptions(model)
    TeamPage(model) -> team_page.subscriptions(model)
    _ -> []
  }
}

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

fn subscribe_effect(
  registry registry: Registry,
  route route: Route,
) -> Effect(Message) {
  let subscriptions = route_subscriptions(route)
  server_component.select(fn(dispatch, subject) {
    // Use route facts for the first registration. Page models that start Loading do not
    // know their precise subscription yet, and a later selector registration can arrive
    // after the loaded-page registration.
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
