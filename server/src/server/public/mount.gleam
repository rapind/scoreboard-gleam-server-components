import generated/routes/public.{
  type Route, Games, GamesId, NotFound, SignIn, Standings, Team,
}
import lustre
import lustre/component
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/public/pages/games as games_page
import server/public/pages/games/id_ as game_detail_page
import server/public/pages/standings as standings_page
import server/public/pages/teams/slug_ as team_page
import sqlight.{type Connection}

pub type Model {
  Model(current_page: Page, current_route: Route)
}

pub type Page {
  GamesPage(model: games_page.Model)
  GameDetailPage(model: game_detail_page.Model)
  StandingsPage(model: standings_page.Model)
  TeamPage(model: team_page.Model)
  NotFoundPage
}

pub type Message {
  PathChanged(path: String)
  GamesPageMsg(msg: games_page.Message)
  GameDetailPageMsg(msg: game_detail_page.Message)
  StandingsPageMsg(msg: standings_page.Message)
  TeamPageMsg(msg: team_page.Message)
}

pub fn app(db: Connection) -> lustre.App(String, Model, Message) {
  lustre.component(
    init: init(db, _),
    update: fn(model, msg) { update(db:, model:, msg:) },
    view: view,
    options: [
      component.on_attribute_change("path", fn(v) { Ok(PathChanged(v)) }),
      component.open_shadow_root(False),
      component.adopt_styles(False),
    ],
  )
}

fn init(db: Connection, initial_path: String) -> #(Model, Effect(Message)) {
  let route = public.parse_path(initial_path)
  load_route(db, route)
}

fn update(
  db db: Connection,
  model model: Model,
  msg msg: Message,
) -> #(Model, Effect(Message)) {
  case msg {
    PathChanged(path) -> {
      let route = public.parse_path(path)
      load_route(db, route)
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
          #(
            Model(..model, current_page: GameDetailPage(new_model)),
            effect.map(effect, GameDetailPageMsg),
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

    StandingsPage(page_model) ->
      standings_page.view(page_model)
      |> element.map(StandingsPageMsg)

    TeamPage(page_model) ->
      team_page.view(page_model)
      |> element.map(TeamPageMsg)

    NotFoundPage -> html.div([], [html.text("Page not found.")])
  }
}

fn load_route(db: Connection, route: Route) -> #(Model, Effect(Message)) {
  case route {
    Games -> {
      let #(page_model, effect) = games_page.init(db)
      #(
        Model(current_page: GamesPage(page_model), current_route: route),
        effect.map(effect, GamesPageMsg),
      )
    }

    GamesId(id) -> {
      let #(page_model, effect) = game_detail_page.init(db:, id:)
      #(
        Model(current_page: GameDetailPage(page_model), current_route: route),
        effect.map(effect, GameDetailPageMsg),
      )
    }

    Standings -> {
      let #(page_model, effect) = standings_page.init(db)
      #(
        Model(current_page: StandingsPage(page_model), current_route: route),
        effect.map(effect, StandingsPageMsg),
      )
    }

    Team(slug) -> {
      let #(page_model, effect) = team_page.init(db:, slug:)
      #(
        Model(current_page: TeamPage(page_model), current_route: route),
        effect.map(effect, TeamPageMsg),
      )
    }

    SignIn -> #(
      Model(current_page: NotFoundPage, current_route: route),
      effect.none(),
    )

    NotFound -> #(
      Model(current_page: NotFoundPage, current_route: route),
      effect.none(),
    )
  }
}
