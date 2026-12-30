import AppKit

enum Style: String, CaseIterable {
  case tentacle = "Tentacle"
  case octopus = "Octopus"
  case flock = "Flock"
  case coral = "Coral Snake"
  case whip = "Whip"
  case candyCane = "Candy Cane"
  case tracers = "Tracers"

  var core: cfx_Style {
    switch self {
    case .tentacle: return cfx_Style(cfx_Style_Tentacle)
    case .octopus: return cfx_Style(cfx_Style_Octopus)
    case .flock: return cfx_Style(cfx_Style_Flock)
    case .coral: return cfx_Style(cfx_Style_Coral)
    case .whip: return cfx_Style(cfx_Style_Whip)
    case .candyCane: return cfx_Style(cfx_Style_CandyCane)
    case .tracers: return cfx_Style(cfx_Style_Tracers)
    }
  }
}

struct Motion {
  static let idleSeconds = Int(coreDefaults.idle_seconds)
  var value: cfx_Motion

  var size: CGSize {
    get { CGSize(width: value.size.width, height: value.size.height) }
    set { value.size = cfx_Size(newValue) }
  }
  var hideWhenIdle: Bool {
    get { value.hide_when_idle }
    set { value.hide_when_idle = newValue }
  }
  var bottomOnly: Bool {
    get { value.bottom_only }
    set { value.bottom_only = newValue }
  }
}

struct Smack {
  let point: Point
  let start: Double
  static let contact = coreDefaults.contact
  static let duration = coreDefaults.duration
}
