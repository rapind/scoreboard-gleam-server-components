import generated/routes/admin.{type Route, AdminGames, NotFound}
import gleam/erlang/process
import lustre
import lustre/attribute
import lustre/component
import lustre/effect.{type Effect}
import lustre/element
import lustre/element/html
import lustre/server_component
import server/admin/pages/games as games_page
import server/broadcast.{type Broadcast, type Registry}
import server/ui
import sqlight

pub type Model {
  Model(current_page: Page)
}

pub type Page {
  AdminGamesPage(model: games_page.Model)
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
    init: fn(p) { init(db, registry, p) },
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
  db: sqlight.Connection,
  registry: Registry,
  _initial_path: String,
) -> #(Model, Effect(Message)) {
  let #(page_model, page_effect) = games_page.init(db)
  let sub_effect = subscribe_effect(registry)
  #(
    Model(current_page: AdminGamesPage(page_model)),
    effect.batch([
      effect.map(page_effect, AdminGamesMsg),
      sub_effect,
    ]),
  )
}

fn update(
  db db: sqlight.Connection,
  registry registry: Registry,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    PathChanged(_path) -> #(model, effect.none())

    BroadcastReceived(broadcast) -> {
      let AdminGamesPage(page_model) = model.current_page
      let #(new_model, _) = games_page.handle_broadcast(page_model, broadcast)
      #(Model(current_page: AdminGamesPage(new_model)), effect.none())
    }

    AdminGamesMsg(inner) -> {
      let AdminGamesPage(page_model) = model.current_page
      let #(new_model, page_effect) = games_page.update(db, page_model, inner)
      publish_if_mutation(registry:, msg: inner, old_model: page_model)
      #(
        Model(current_page: AdminGamesPage(new_model)),
        effect.map(page_effect, AdminGamesMsg),
      )
    }
  }
}

fn explainer(route: Route) -> element.Element(Message) {
  case route {
    AdminGames ->
      ui.page_explainer("What this page exercises", [
        "Route: generated from the admin Mount file path for /admin/games.",
        "Load: queries admin games and teams data via SQL during page init.",
        "Events: CreateGame, ScoreUpdated, and GameFinalized mutations use server-component effects.",
        "Broadcast: publishes GameCreated and GameUpdated events to public pages.",
        "Fanout: another admin tab running the same page patches the same score cards.",
      ])
    NotFound ->
      ui.page_explainer("What this page exercises", [
        "Route: falls through the generated admin router to NotFound.",
        "Load: no page data is loaded.",
        "Broadcast: no subscription is registered for this route.",
      ])
  }
}

fn view(model: Model) -> element.Element(Message) {
  let AdminGamesPage(page_model) = model.current_page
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
        ui.nav_link("/admin/games", "Admin", True),
        ui.sign_out_button(),
        ui.theme_switch(),
      ]),
    ]),
    explainer(AdminGames),
    element.map(games_page.view(page_model), AdminGamesMsg),
  ])
}

//
// Broadcast
//

fn subscribe_effect(registry: Registry) -> Effect(Message) {
  server_component.select(fn(_dispatch, subject) {
    broadcast.subscribe(registry:, subject:, subscriptions: [broadcast.AllGames])
    process.new_selector()
    |> process.select(for: subject)
    |> process.map_selector(fn(b) { BroadcastReceived(b) })
    |> fn(sel) { sel }
  })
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
    games_page.GameCreated(game) ->
      broadcast.publish(
        registry:,
        broadcast: broadcast.GameCreated(game: games_page.admin_game_to_live(
          game,
          teams,
        )),
      )
    _ -> Nil
  }
}
