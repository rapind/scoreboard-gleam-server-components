//// Public standings page.
////
//// This page demonstrates an aggregate view. It loads from SQLite like any
//// other page, but incoming game broadcasts reload the aggregate through the
//// app-owned subscription policy instead of being handled by generated Proute
//// dispatch.

import generated/proute/public/page_input
import generated/sql/server/standings_sql
import gleam/int
import gleam/io
import gleam/list
import gleam/option
import gleam/string
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import server/broadcast.{type BroadcastSubscription, AllGames}
import server/page_context.{type PageContext}
import server/ui

pub type Model {
  Loading
  Loaded(rows: List(StandingRow))
  Failed
}

pub type StandingRow {
  StandingRow(
    team_code: String,
    team_name: String,
    team_slug: String,
    wins: Int,
    losses: Int,
    points_for: Int,
    points_against: Int,
  )
}

pub type Message {
  LoadedStandings(rows: List(StandingRow))
  LoadFailed
}

/// Start the standings page during live navigation.
pub fn init(
  page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> #(Model, Effect(Message)) {
  #(Loading, load_standings(page_context))
}

/// Build standings synchronously for the first server-rendered document.
pub fn initial_model(
  page_context: PageContext,
  _query_params: page_input.QueryParams,
) -> Model {
  case load_standings_data(page_context) {
    Ok(rows) -> Loaded(rows:)
    Error(Nil) -> Failed
  }
}

pub fn load_standings_data(
  page_context: PageContext,
) -> Result(List(StandingRow), Nil) {
  case standings_sql.list_standings(page_context) {
    Ok(rows) -> Ok(list.map(rows, row_to_standing))
    Error(e) -> {
      io.println_error("Failed to load standings: " <> string.inspect(e))
      Error(Nil)
    }
  }
}

/// Apply messages produced by the standings page's own load effect.
pub fn update(_model: Model, msg: Message) -> #(Model, Effect(Message)) {
  case msg {
    LoadedStandings(rows) -> #(Loaded(rows:), effect.none())
    LoadFailed -> #(Failed, effect.none())
  }
}

/// Render only the standings page body. The mount owns the surrounding shell.
pub fn view(model: Model) -> Element(Message) {
  case model {
    Loading ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("League table", ""),
          html.p([attribute.class("muted")], [html.text("Loading standings...")]),
        ]),
      ])
    Failed ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("League table", ""),
          html.p([attribute.class("muted")], [
            html.text("Failed to load standings."),
          ]),
        ]),
      ])
    Loaded(rows) ->
      html.main([], [
        html.section([attribute.class("panel")], [
          ui.section_head("League table", ""),
          case rows {
            [] ->
              html.p([attribute.class("muted")], [
                html.text("Waiting for standings..."),
              ])
            _ ->
              html.table([attribute.class("standings-table")], [
                html.thead([], [
                  html.tr([], [
                    html.th([], [html.text("Team")]),
                    html.th([], [html.text("W")]),
                    html.th([], [html.text("L")]),
                    html.th([], [html.text("PF")]),
                    html.th([], [html.text("PA")]),
                  ]),
                ]),
                html.tbody([], list.map(rows, render_row)),
              ])
          },
        ]),
      ])
  }
}

fn render_row(row: StandingRow) -> Element(Message) {
  html.tr([], [
    html.td([], [
      html.a([attribute.href("/teams/" <> row.team_slug)], [
        html.strong([], [html.text(row.team_code)]),
        html.text(" " <> row.team_name),
      ]),
    ]),
    html.td([], [html.text(int.to_string(row.wins))]),
    html.td([], [html.text(int.to_string(row.losses))]),
    html.td([], [html.text(int.to_string(row.points_for))]),
    html.td([], [html.text(int.to_string(row.points_against))]),
  ])
}

pub fn subscriptions(_model: Model) -> List(BroadcastSubscription) {
  [AllGames]
}

pub fn reload(page_context: PageContext) -> Effect(Message) {
  effect.map(load_standings(page_context), fn(msg) { msg })
}

fn load_standings(page_context: PageContext) -> Effect(Message) {
  effect.from(fn(dispatch) {
    case load_standings_data(page_context) {
      Ok(rows) -> dispatch(LoadedStandings(rows))
      Error(Nil) -> dispatch(LoadFailed)
    }
  })
}

fn row_to_standing(row: standings_sql.ListStandingsRow) -> StandingRow {
  StandingRow(
    team_code: option.unwrap(row.team_code, ""),
    team_name: row.team_name,
    team_slug: row.slug,
    wins: row.wins,
    losses: row.losses,
    points_for: row.points_for,
    points_against: row.points_against,
  )
}
