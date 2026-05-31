import envoy
import gleeunit/should
import server/config

pub fn port_defaults_to_8080_test() -> Nil {
  let original = envoy.get("PORT")
  envoy.unset("PORT")

  should.equal(config.port(), 8080)

  restore_env("PORT", original)
}

pub fn port_reads_env_test() -> Nil {
  let original = envoy.get("PORT")
  envoy.set("PORT", "9001")

  should.equal(config.port(), 9001)

  restore_env("PORT", original)
}

pub fn port_falls_back_when_env_is_invalid_test() -> Nil {
  let original = envoy.get("PORT")
  envoy.set("PORT", "nope")

  should.equal(config.port(), 8080)

  restore_env("PORT", original)
}

fn restore_env(key: String, value: Result(String, Nil)) -> Nil {
  case value {
    Ok(previous) -> envoy.set(key, previous)
    Error(Nil) -> envoy.unset(key)
  }
}
