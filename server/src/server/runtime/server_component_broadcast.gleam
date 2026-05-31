//// Lustre server-component helpers for broadcast subscriptions.
////
//// Mounts decide which broadcast interests matter for the current route or
//// page. This module owns the Lustre server-component mechanics needed to turn
//// those interests into a long-lived process selector.

import gleam/erlang/process.{type Subject}
import gleam/option.{type Option, None, Some}
import lustre/effect.{type Effect}
import lustre/server_component
import server/broadcast.{
  type Broadcast, type BroadcastSubscription, type Registry,
}

/// Register a server-component process subject with the broadcast registry.
///
/// `on_subject` lets a mount store the subject when it needs to replace
/// subscriptions later. Mounts that do not need the subject can return `None`.
pub fn subscribe_effect(
  registry registry: Registry,
  subscriptions subscriptions: List(BroadcastSubscription),
  on_subject on_subject: fn(Subject(Broadcast)) -> Option(msg),
  on_broadcast on_broadcast: fn(Broadcast) -> msg,
) -> Effect(msg) {
  case subscriptions {
    [] -> effect.none()
    _ ->
      server_component.select(fn(dispatch, subject) {
        broadcast.subscribe(registry:, subject:, subscriptions:)
        case on_subject(subject) {
          Some(message) -> dispatch(message)
          None -> Nil
        }
        process.new_selector()
        |> process.select(for: subject)
        |> process.map_selector(on_broadcast)
        |> fn(sel) { sel }
      })
  }
}
