//// Shared UI components for Baseline server-component views.
////
//// Pure Lustre elements used by public and admin pages.

import gleam/list
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg

// nolint: label_possible -- parameter meanings are self-evident from the function name; adding labels at 6+ call sites adds noise without gain.
pub fn page_explainer(summary: String, points: List(String)) -> Element(msg) {
  html.section([attribute.class("page-explainer")], [
    html.details([], [
      html.summary([], [html.text(summary)]),
      html.ul(
        [],
        list.map(points, fn(point) { html.li([], [html.text(point)]) }),
      ),
    ]),
  ])
}

/// Static theme-switch markup. The client JS (nav_ffi.mjs) handles toggle
/// events via a delegated click listener and cookie-based theme persistence.
pub fn theme_switch() -> Element(msg) {
  html.label([attribute.class("theme-switch")], [
    sun_icon(),
    html.input([
      attribute.type_("checkbox"),
      attribute.role("switch"),
    ]),
    moon_icon(),
  ])
}

fn sun_icon() -> Element(msg) {
  svg.svg(icon_attrs("Light mode"), [
    svg.circle([
      attribute.attribute("cx", "12"),
      attribute.attribute("cy", "12"),
      attribute.attribute("r", "5"),
    ]),
    svg.line(line_attrs(x1: "12", y1: "1", x2: "12", y2: "3")),
    svg.line(line_attrs(x1: "12", y1: "21", x2: "12", y2: "23")),
    svg.line(line_attrs(x1: "4.22", y1: "4.22", x2: "5.64", y2: "5.64")),
    svg.line(line_attrs(x1: "18.36", y1: "18.36", x2: "19.78", y2: "19.78")),
    svg.line(line_attrs(x1: "1", y1: "12", x2: "3", y2: "12")),
    svg.line(line_attrs(x1: "21", y1: "12", x2: "23", y2: "12")),
    svg.line(line_attrs(x1: "4.22", y1: "19.78", x2: "5.64", y2: "18.36")),
    svg.line(line_attrs(x1: "18.36", y1: "5.64", x2: "19.78", y2: "4.22")),
  ])
}

fn moon_icon() -> Element(msg) {
  svg.svg(icon_attrs("Dark mode"), [
    svg.path([
      attribute.attribute(
        "d",
        "M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z",
      ),
    ]),
  ])
}

fn icon_attrs(label: String) -> List(attribute.Attribute(msg)) {
  [
    attribute.width(16),
    attribute.height(16),
    attribute.attribute("viewBox", "0 0 24 24"),
    attribute.attribute("fill", "none"),
    attribute.attribute("stroke", "currentColor"),
    attribute.attribute("stroke-width", "2"),
    attribute.class("theme-icon"),
    attribute.attribute("role", "img"),
    attribute.attribute("aria-label", label),
  ]
}

fn line_attrs(
  x1 x1: String,
  y1 y1: String,
  x2 x2: String,
  y2 y2: String,
) -> List(attribute.Attribute(msg)) {
  [
    attribute.attribute("x1", x1),
    attribute.attribute("y1", y1),
    attribute.attribute("x2", x2),
    attribute.attribute("y2", y2),
  ]
}

// nolint: label_possible -- parameter meanings are self-evident from the function name.
pub fn section_head(title: String, subtitle: String) -> Element(msg) {
  html.div([attribute.class("section-head")], [
    html.div([], [
      html.h1([], [html.text(title)]),
      case subtitle {
        "" -> html.span([], [])
        s -> html.p([attribute.class("muted")], [html.text(s)])
      },
    ]),
  ])
}

// nolint: label_possible -- parameter meanings are self-evident from the function name.
pub fn status_badge(period: String, is_final: Bool) -> Element(msg) {
  case is_final {
    True -> html.span([attribute.class("badge final")], [html.text("Final")])
    False ->
      case period {
        "" -> html.span([attribute.class("badge")], [html.text("Scheduled")])
        _ -> html.span([attribute.class("badge live")], [html.text(period)])
      }
  }
}

pub fn nav_link(
  href href: String,
  label label: String,
  is_active is_active: Bool,
) -> Element(msg) {
  html.a(
    [
      attribute.href(href),
      attribute.class(case is_active {
        True -> "active"
        False -> ""
      }),
    ],
    [html.text(label)],
  )
}

pub fn not_found_view() -> Element(msg) {
  html.main([attribute.class("panel")], [
    html.h1([], [html.text("Not found")]),
    html.p([attribute.class("muted")], [
      html.text("This page does not exist."),
    ]),
  ])
}

pub fn sign_out_button() -> Element(msg) {
  html.a([attribute.href("/sign_out")], [html.text("Sign Out")])
}
