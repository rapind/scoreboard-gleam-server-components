import gleam/erlang/process
import lustre
import lustre/component
import lustre/effect.{type Effect}
import lustre/element
import lustre/server_component
import server/admin/pages/games as games_page
import server/broadcast.{type Broadcast, type Registry}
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
      component.open_shadow_root(False),
      component.adopt_styles(False),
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

fn view(model: Model) -> element.Element(Message) {
  let AdminGamesPage(page_model) = model.current_page
  games_page.view(page_model) |> element.map(AdminGamesMsg)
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
