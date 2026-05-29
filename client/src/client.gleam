import gleam/dynamic
import gleam/string
import nav

pub fn main() -> Nil {
  let element = find_element()
  let route = get_route(element)
  let mount = nav.classify_mount(route)

  // Intercept link clicks
  add_click_listener(fn(href) {
    let path = case href {
      "/" -> "/"
      _ ->
        case string.starts_with(href, "/") {
          True -> href
          False -> "/" <> href
        }
    }
    case nav.should_intercept(mount:, path:) {
      True -> {
        navigate_to(href)
        True
      }
      False -> False
    }
  })

  // Intercept back/forward
  add_popstate_listener(fn(path) {
    case nav.should_intercept(mount:, path:) {
      True -> set_path(element, path)
      False -> Nil
    }
  })

  Nil
}

@external(javascript, "./nav_ffi.mjs", "find_element")
fn find_element() -> dynamic.Dynamic

@external(javascript, "./nav_ffi.mjs", "get_route")
fn get_route(element: dynamic.Dynamic) -> String

@external(javascript, "./nav_ffi.mjs", "navigate_to")
fn navigate_to(href: String) -> Nil

@external(javascript, "./nav_ffi.mjs", "add_click_listener")
fn add_click_listener(callback: fn(String) -> Bool) -> Nil

@external(javascript, "./nav_ffi.mjs", "add_popstate_listener")
fn add_popstate_listener(callback: fn(String) -> Nil) -> Nil

@external(javascript, "./nav_ffi.mjs", "set_path")
fn set_path(element: dynamic.Dynamic, path: String) -> Nil
