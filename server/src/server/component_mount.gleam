import gleam/list
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/server_component

pub fn render(
  route route: String,
  path path: String,
  shell shell: String,
  theme theme: String,
  shadow_assets shadow_assets: List(Element(message)),
  fallback fallback: Element(message),
) -> Element(message) {
  server_component.element(
    [
      server_component.route(route),
      attribute.attribute("path", path),
      attribute.attribute("data-shell", shell),
      attribute.attribute("data-theme", theme),
      server_component.method(server_component.WebSocket),
    ],
    [
      html.template(
        [attribute.shadowrootmode("open")],
        list.append(shadow_assets, [fallback]),
      ),
    ],
  )
}
