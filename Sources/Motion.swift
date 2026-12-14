import AppKit

enum Edge: CaseIterable {
  case left, right, bottom, top
  var axis: Point {
    switch self {
    case .left: return Point(x: 1, y: 0)
    case .right: return Point(x: -1, y: 0)
    case .bottom: return Point(x: 0, y: 1)
    case .top: return Point(x: 0, y: -1)
    }
  }
  func distance(_ p: Point, _ size: CGSize) -> Double {
    switch self {
    case .left: return p.x
    case .right: return size.width - p.x
    case .bottom: return p.y
    case .top: return size.height - p.y
    }
  }
}

struct Motion {
  var edge = Edge.left
  var tip = Point.zero
  var extensionAmount = 0.0
  var speed = 0.0
  var anchor: Point { tip - edge.axis * (edge.distance(tip, size) + 85) }
  var size: CGSize
  var center: Point { anchor + (tip - anchor) * smooth(extensionAmount) }
  var area: CGRect {
    if extensionAmount == 0 { return .zero }
    return CGRect(origin: anchor, size: .zero).union(CGRect(origin: center, size: .zero))
      .insetBy(dx: -160, dy: -160)
  }
  mutating func step(target: Point?, dt: Double) {
    guard let target else {
      extensionAmount = max(0, extensionAmount - dt * 6)
      return
    }
    let nearest = Edge.allCases.min { $0.distance(target, size) < $1.distance(target, size) }!
    if extensionAmount == 0 {
      edge = nearest
      tip = target
      speed = 0
    }
    let offset = target - tip
    let gain = 1 - exp(-dt * 21)
    tip = tip + offset * gain
    speed += (clamp(offset.length / 125) - speed) * gain
    if nearest != edge && edge.distance(target, size) - nearest.distance(target, size) > 10 {
      extensionAmount = max(0, extensionAmount - dt * 6)
    } else {
      extensionAmount = min(1, extensionAmount + dt * 4)
    }
  }
}
