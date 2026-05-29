import generated/routes/public.{
  type Route, Games, GamesId, NotFound, SignIn, Standings, Team,
}
import gleam/erlang/process
import gleam/option.{type Option, None, Some}
import lustre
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
import server/public/pages/sign_in as sign_in_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
import sqlight.{type Connection}

type SubSubject =
  Option(process.Subject(Broadcast))

pub type Model {
  Model(current_page: Page, current_route: Route, sub_subject: SubSubject)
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
) -> lustre.App(String, Model, Message) {
  lustre.component(
    init: fn(p) { init(db:, registry:, initial_path: p) },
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
  db db: Connection,
  registry registry: Registry,
  initial_path initial_path: String,
) -> #(Model, Effect(Message)) {
  let route = public.parse_path(initial_path)
  let #(model, page_effect) = load_route(db:, route:, raw_path: initial_path)
  // Create the single persistent subject via server_component.select.
  // All future subscription changes reuse this subject's registry entry.
  let sub_effect = subscribe_effect(registry, model.current_page)
  #(model, effect.batch([page_effect, sub_effect]))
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

    StoreSubject(subject) -> #(
      Model(..model, sub_subject: Some(subject)),
      effect.none(),
    )

    PathChanged(path) -> {
      let route = public.parse_path(path)
      let #(new_model, page_effect) = load_route(db:, route:, raw_path: path)
      // Reuse the existing persistent subject; just update registry subscriptions.
      case model.sub_subject {
        Some(sub) ->
          broadcast.subscribe(
            registry:,
            subject: sub,
            subscriptions: page_subscriptions(new_model.current_page),
          )
        None -> Nil
      }
      #(new_model, page_effect)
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

fn view(model: Model) -> Element(Message) {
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

    NotFoundPage -> html.div([], [html.text("Page not found.")])
  }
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
      #(Model(..model, current_page: TeamPage(new_model)), effect.none())
    }
    _ -> #(model, effect.none())
  }
}

fn subscribe_effect(registry: Registry, page: Page) -> Effect(Message) {
  let subs = page_subscriptions(page)
  server_component.select(fn(dispatch, subject) {
    broadcast.subscribe(registry:, subject:, subscriptions: subs)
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
) -> #(Model, Effect(Message)) {
  case route {
    Games -> {
      let #(page_model, effect) = games_page.init(db)
      #(
        Model(
          current_page: GamesPage(page_model),
          current_route: route,
          sub_subject: None,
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
        ),
        effect.map(effect, StandingsPageMsg),
      )
    }

    Team(slug) -> {
      let #(page_model, effect) = team_page.init(db:, slug:)
      #(
        Model(
          current_page: TeamPage(page_model),
          current_route: route,
          sub_subject: None,
        ),
        effect.map(effect, TeamPageMsg),
      )
    }

    NotFound -> #(
      Model(current_page: NotFoundPage, current_route: route, sub_subject: None),
      effect.none(),
    )
  }
}
