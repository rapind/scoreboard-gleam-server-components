import gleam/erlang/process.{type Subject}
import gleam/io
import gleam/list
import gleam/option.{type Option, None, Some}

//
// Types
//

pub type LiveGame {
  LiveGame(
    id: Int,
    home_code: String,
    home_name: String,
    home_slug: String,
    away_code: String,
    away_name: String,
    away_slug: String,
    home_score: Int,
    away_score: Int,
    period: String,
    is_final: Bool,
  )
}

pub type Broadcast {
  GameUpdated(game: LiveGame)
}

pub type BroadcastSubscription {
  ExactGame(id: Int)
  TeamInvolved(code: String)
  TeamSlug(slug: String)
  FinalizedGames
  AllGames
}

//
// Matching
//

pub fn matches(
  subscription subscription: BroadcastSubscription,
  game game: LiveGame,
) -> Bool {
  case subscription {
    ExactGame(id:) -> game.id == id
    TeamInvolved(code:) -> game.home_code == code || game.away_code == code
    TeamSlug(slug:) -> game.home_slug == slug || game.away_slug == slug
    FinalizedGames -> game.is_final
    AllGames -> True
  }
}

pub fn matches_broadcast(
  subscription subscription: BroadcastSubscription,
  broadcast broadcast: Broadcast,
) -> Bool {
  let GameUpdated(game) = broadcast
  matches(subscription:, game:)
}

pub fn matches_any(
  subscriptions subscriptions: List(BroadcastSubscription),
  game game: LiveGame,
) -> Bool {
  list.any(subscriptions, fn(sub) { matches(subscription: sub, game:) })
}

//
// Registry
//

pub type RegistryMsg {
  Subscribe(
    subject: Subject(Broadcast),
    subscriptions: List(BroadcastSubscription),
  )
  Unsubscribe(subject: Subject(Broadcast))
  Publish(broadcast: Broadcast)
}

type Subscriber {
  Subscriber(
    subject: Subject(Broadcast),
    subscriptions: List(BroadcastSubscription),
  )
}

pub type Registry {
  Registry(message_subject: Subject(RegistryMsg))
}

pub fn spawn_registry() -> Registry {
  let return_subject = process.new_subject()
  let _pid =
    process.spawn(fn() {
      let subject = process.new_subject()
      process.send(return_subject, subject)
      registry_loop(subject, [])
    })
  case process.receive(from: return_subject, within: 5000) {
    Ok(subject) -> Registry(message_subject: subject)
    Error(Nil) -> {
      io.println_error(
        "registry: failed to start within timeout, using fallback",
      )
      Registry(message_subject: process.new_subject())
    }
  }
}

fn registry_loop(
  subject: Subject(RegistryMsg),
  subscribers: List(Subscriber),
) -> Nil {
  case process.receive(from: subject, within: 5000) {
    Ok(Subscribe(sub, subs)) ->
      registry_loop(subject, [
        Subscriber(subject: sub, subscriptions: subs),
        ..list.filter(subscribers, fn(s) { s.subject != sub })
      ])

    Ok(Unsubscribe(sub)) ->
      registry_loop(
        subject,
        list.filter(subscribers, fn(s) { s.subject != sub }),
      )

    Ok(Publish(broadcast)) -> {
      list.each(subscribers, fn(sub) {
        let deliver =
          list.any(sub.subscriptions, fn(s) {
            matches_broadcast(subscription: s, broadcast:)
          })
        case deliver {
          True -> process.send(sub.subject, broadcast)
          False -> Nil
        }
      })
      registry_loop(subject, subscribers)
    }

    _ -> registry_loop(subject, subscribers)
  }
}

pub fn subscribe(
  registry registry: Registry,
  subject subject: Subject(Broadcast),
  subscriptions subscriptions: List(BroadcastSubscription),
) -> Nil {
  process.send(registry.message_subject, Subscribe(subject:, subscriptions:))
}

/// Replace subscriptions when the runtime subject is available.
///
/// Server components learn their process subject after startup. This helper
/// lets mounts ask for the current broadcast interests without caring whether
/// the subject has been stored yet.
pub fn replace_subscriptions(
  registry registry: Registry,
  subject subject: Option(Subject(Broadcast)),
  subscriptions subscriptions: List(BroadcastSubscription),
) -> Nil {
  case subject {
    Some(sub) ->
      case subscriptions {
        [] -> unsubscribe(registry:, subject: sub)
        _ -> subscribe(registry:, subject: sub, subscriptions:)
      }
    None -> Nil
  }
}

pub fn unsubscribe(
  registry registry: Registry,
  subject subject: Subject(Broadcast),
) -> Nil {
  process.send(registry.message_subject, Unsubscribe(subject:))
}

pub fn publish(
  registry registry: Registry,
  broadcast broadcast: Broadcast,
) -> Nil {
  process.send(registry.message_subject, Publish(broadcast:))
}
