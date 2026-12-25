import AppKit

enum Edge: Int, CaseIterable {
  case bottom, right, top, left
  func distance(_ p: Point, _ size: CGSize) -> Double {
    switch self {
    case .left: return p.x
    case .right: return size.width - p.x
    case .bottom: return p.y
    case .top: return size.height - p.y
    }
  }
}

// Track arc length on a rounded rectangle outside the screen. Interpolating
// this coordinate keeps the root offscreen even when crossing opposite edges.
struct Perimeter {
  let size: CGSize
  let radius = 112.0
  var corner: Double { radius * .pi / 2 }
  var length: Double { 2 * (size.width + size.height) + 4 * corner }

  func position(_ p: Point, on edge: Edge) -> Double {
    let half = length / 2
    switch edge {
    case .bottom: return p.x
    case .right: return size.width + corner + p.y
    case .top: return half + size.width - p.x
    case .left: return half + size.width + corner + size.height - p.y
    }
  }

  func delta(from start: Double, to end: Double) -> Double {
    (end - start).remainder(dividingBy: length)
  }

  // Average the tangent across a span so rotation eases in and out of corners.
  func inward(at position: Double, span: Double) -> Point {
    let normal = (point(position + span) - point(position - span)).normal
    return normal * (1 / max(1, normal.length))
  }

  func point(_ position: Double) -> Point {
    var d = position.truncatingRemainder(dividingBy: length)
    if d < 0 { d += length }
    var origin = Point.zero
    var direction = Point(x: 1, y: 0)
    for span in [size.width, size.height, size.width, size.height] {
      if d <= span { return origin + direction * d - direction.normal * radius }
      origin = origin + direction * span
      d -= span
      if d <= corner {
        let a = d / radius
        return origin + direction * (radius * sin(a)) - direction.normal * (radius * cos(a))
      }
      d -= corner
      direction = direction.normal
    }
    return Point(x: 0, y: -radius)
  }
}

struct Motion {
  var edge = Edge.left
  var tip = Point.zero
  var extensionAmount = 0.0
  var speed = 0.0
  var size: CGSize
  var bottomOnly = false
  private(set) var position = 0.0
  private var velocity = 0.0
  private var leadTime = 0.0
  private var trailingTip = Point.zero

  // Start the arm facing into the display. A slower follow point pulls the
  // middle of the arm behind the tip when the cursor changes direction.
  var bend: Double {
    let root = anchor
    let axis = tip - root
    let path = Perimeter(size: size)
    let span = min(480, min(size.width, size.height) * 0.45)
    let inward = path.inward(at: position, span: span)
    let normal = axis.normal * (1 / max(1, axis.length))
    func lateral(_ p: Point) -> Double { p.x * normal.x + p.y * normal.y }
    let turn = lateral(inward)
    let drag = lateral(trailingTip - tip)
    let limit = 260 * tanh(axis.length / 650)
    return limit * tanh(turn * 1.6 + drag / max(1, limit) * 0.5) * smooth(extensionAmount)
  }
  init(size: CGSize) { self.size = size }
  var anchor: Point { Perimeter(size: size).point(position) }
  var center: Point { anchor + (tip - anchor) * smooth(extensionAmount) }
  var area: CGRect { area(including: nil) }
  func area(including click: Point?) -> CGRect {
    if extensionAmount == 0 { return .zero }
    let margin = 220 + abs(bend)
    var rect = CGRect(origin: anchor, size: .zero).union(CGRect(origin: center, size: .zero))
    if let click { rect = rect.union(CGRect(origin: click, size: .zero)) }
    return rect.insetBy(dx: -margin, dy: -margin)
  }
  static let idleSeconds = 10
  var hideWhenIdle = true
  private var lastPointer: Point?
  private var lastMovement = 0.0

  // Measure actual pointer inactivity, independent of the simulated arm and
  // the capped animation time step. Keep the last sample while hidden.
  mutating func update(target: Point?, now: Double, dt: Double, clicked: Bool = false) {
    if clicked || target != lastPointer || !hideWhenIdle {
      lastMovement = now
      lastPointer = target
    }
    if target != nil && hideWhenIdle && now - lastMovement >= Double(Self.idleSeconds) {
      extensionAmount = max(0, extensionAmount - dt / 0.95)
      return
    }
    step(target: target, dt: dt)
  }

  mutating func step(target: Point?, dt: Double) {
    guard let target else {
      extensionAmount = max(0, extensionAmount - dt * 6)
      return
    }
    let starting = extensionAmount == 0
    if starting {
      tip = target
      trailingTip = target
      leadTime = 0
      speed = 0
      velocity = 0
    }
    let offset = target - tip
    let gain = 1 - exp(-dt * 21)
    tip = tip + offset * gain
    trailingTip = trailingTip + (tip - trailingTip) * (1 - exp(-dt * 3))
    speed += (clamp(offset.length / 125) - speed) * gain
    extensionAmount = min(1, extensionAmount + dt / 1.65)
    if bottomOnly {
      // The straight bottom segment uses x as its perimeter coordinate.
      // Let the foot trail horizontally without ever steering around a corner.
      let margin = min(96, size.width / 2)
      edge = .bottom
      position = max(margin, min(size.width - margin, trailingTip.x))
      return
    }
    let path = Perimeter(size: size)
    let nearest = Edge.allCases.min { $0.distance(target, size) < $1.distance(target, size) }!
    if starting || edge.distance(target, size) - nearest.distance(target, size) > 10 {
      edge = nearest
    }
    var goal = path.position(tip, on: edge)
    // Blend adjacent projections near the diagonal of each corner.
    let adjacent = Edge.allCases.filter { abs($0.rawValue - edge.rawValue) % 2 == 1 }
    let other = adjacent.min { $0.distance(tip, size) < $1.distance(tip, size) }!
    let gap = other.distance(tip, size) - edge.distance(tip, size)
    let blend = smooth(0.5 - gap / 160)
    goal += path.delta(from: goal, to: path.position(tip, on: other)) * blend
    if starting { position = goal }

    // Give the tip a head start after resting. Keep moving through subsequent
    // cursor changes so continuous movement never resets the delay.
    let error = -path.delta(from: position, to: goal)
    if abs(error) < 1 && abs(velocity) < 2 {
      leadTime = 0
    } else {
      leadTime += dt
    }
    if leadTime >= 0.45 || abs(velocity) >= 2 {
      // Limit spring acceleration at long range to cruise around half the
      // perimeter in ~12 seconds, leaving time to ease into the final pose.
      let rate = 3.0
      let cruise = path.length / 24
      let limit = 2 * cruise / rate
      let displacement = max(-limit, min(limit, error))
      let decay = exp(-rate * dt)
      let impulse = (velocity + rate * displacement) * dt
      position += (displacement + impulse) * decay - displacement
      velocity = (velocity - rate * impulse) * decay
    } else {
      velocity = 0
    }
  }
}
