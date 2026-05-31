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
import server/broadcast.{type Broadcast, type Registry}
import server/ui
import sqlight

pub type Model {
  Model(current_page: Page, current_route: Route)
}

pub type Page {
  AdminGamesPage(model: games_page.Model)
  AdminNotFoundPage
}

pub type Message {
  PathChanged(path: String)
  BroadcastReceived(broadcast: Broadcast)
  AdminGamesMsg(msg: games_page.Message)
}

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

pub fn ssr_view(
  db db: sqlight.Connection,
  path path: String,
) -> element.Element(Message) {
  admin.parse_path(path)
  |> load_route(db:, route: _)
  |> view
}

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
        "Route: unmatched admin paths render the Not Found state inside the admin mount.",
        "Load: no admin data is queried for this state.",
        "Live updates: no broadcast subscription is needed for this state.",
      ])
  }
}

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
