import AppKit

// The last S-bend stays visible even at full reach, with a smooth join at both ends.
for snake in [true, false] {
  for time in stride(from: 0.0, through: 6.0, by: 0.1) {
    let neck = Neck(length: 1600, time: time, snake: snake)
    precondition(neck.offset(neck.span * 0.25) < -20)
    precondition(neck.offset(neck.span * 0.75) > 20)
    precondition(abs(neck.offset(0.01)) < 0.001)
    precondition(abs(neck.offset(neck.span - 0.01)) < 0.001)
    precondition(neck.offset(neck.span + 1) == 0)
  }
}

var m = Motion(size: CGSize(width: 1200, height: 900))
for (edge, target) in [
  (Edge.left, Point(x: 320, y: 400)), (.top, Point(x: 600, y: 850)),
  (.right, Point(x: 1100, y: 440)), (.bottom, Point(x: 700, y: 30)),
] {
  for _ in 0..<120 { m.step(target: target, dt: 1 / 60) }
  precondition(m.edge == edge && (m.center - target).length < 0.1)
}
for _ in 0..<20 { m.step(target: nil, dt: 1 / 60) }
precondition(m.area.isEmpty)
// Trace each corner in both directions, including the perimeter wrap at zero.
for hz in [60.0, 120.0] {
  var idle = Motion(size: m.size)
  let pointer = Point(x: 400, y: 300)
  var rotations = 0
  func advance(_ from: Double, _ to: Double, _ point: Point) {
    for n in Int(from * hz)..<Int(to * hz) {
      if idle.update(target: point, now: Double(n) / hz, dt: 1 / hz) { rotations += 1 }
    }
  }
  precondition(idle.hideWhenIdle && idle.area.isEmpty)
  advance(0, 0.5, pointer)
  precondition(idle.extensionAmount > 0 && idle.extensionAmount < 0.4)
  advance(0.5, 10, pointer)
  precondition(idle.extensionAmount == 1)
  advance(10, 10.5, pointer)
  precondition(idle.extensionAmount > 0 && idle.extensionAmount < 0.6)
  let moved = pointer + Point(x: 1, y: 0)
  advance(10.5, 20.5, moved)
  precondition(idle.extensionAmount == 1)
  precondition(rotations == 0)
  advance(20.5, 24, moved)
  precondition(rotations == 1)
  precondition(idle.area.isEmpty)
  advance(24, 24.5, pointer)
  precondition(idle.extensionAmount > 0 && idle.extensionAmount < 0.4)
  advance(24.5, 36, pointer)
  precondition(idle.area.isEmpty)
  idle.hideWhenIdle = false
  advance(36, 48, pointer)
  precondition(rotations == 2)
  precondition(idle.extensionAmount == 1)
  // A stationary cursor beyond the corner used to make the arm snap
  // backwards as its base passed from the straight onto the arc.
  var crossing = Motion(size: m.size)
  var previousRate = 0.0
  for frame in 0..<Int(14 * hz) {
    let before = crossing.bend
    let target = Double(frame) < hz ? Point(x: 176, y: 25) : Point(x: 1175, y: 450)
    crossing.step(target: target, dt: 1 / hz)
    let rate = (crossing.bend - before) * hz
    if Double(frame) > 3 * hz {
      precondition(abs(rate - previousRate) * hz < 400)
    }
    previousRate = rate
  }
  var chase = Motion(size: m.size)
  let start = Point(x: 25, y: 450)
  let finish = Point(x: 1175, y: 450)
  for _ in 0..<Int(2 * hz) { chase.step(target: start, dt: 1 / hz) }
  let root = chase.anchor
  for frame in 1...Int(15 * hz) {
    chase.step(target: finish, dt: 1 / hz)
    if frame == Int(0.4 * hz) {
      precondition(chase.anchor == root && (chase.center - finish).length < 1)
    }
    if frame == Int(7 * hz) {
      precondition(abs(chase.bend) > 100 && abs(chase.anchor.x - 600) < 200)
    }
  }
  precondition((chase.anchor - Point(x: 1312, y: 450)).length < 1)
  for x in [0.0, 1200.0] {
    for y in [0.0, 900.0] {
      let corner = Point(x: x, y: y)
      var arm = Motion(size: m.size)
      var closest = Double.infinity
      for _ in 0..<Int(2 * hz) {
        arm.step(target: corner + Point(x: x == 0 ? 16 : -16, y: y == 0 ? 176 : -176), dt: 1 / hz)
      }
      for frame in 0...Int(hz * 12) {
        let phase = Double(frame) / hz
        let t = clamp(phase - 0.5) - clamp(phase - 6)
        let target =
          corner
          + Point(x: (x == 0 ? 1 : -1) * (16 + 160 * t), y: (y == 0 ? 1 : -1) * (176 - 160 * t))
        let old = arm.anchor
        arm.step(target: target, dt: 1 / hz)

        precondition(arm.extensionAmount == 1)
        precondition((arm.anchor - old).length < 210 / hz)
        let q = arm.anchor
        let projected = Point(x: min(1200, max(0, q.x)), y: min(900, max(0, q.y)))
        precondition(abs((q - projected).length - 112) < 0.001)
        closest = min(closest, (q - corner).length)
      }
      precondition(closest < 112.01)
    }
  }
}
for style in Style.allCases {
  for _ in 0..<100 { precondition(style.next() != style) }
}
let gallery = CommandLine.arguments.contains("--gallery")
let height = gallery ? 1120 : 660
let g = CGContext(
  data: nil, width: 680, height: height, bitsPerComponent: 8, bytesPerRow: 0,
  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
g.setFillColor(CGColor(gray: 0.9, alpha: 1))
g.fill(CGRect(x: 0, y: 0, width: 680, height: height))
let lengths =
  gallery ? Array(repeating: 580.0, count: Style.allCases.count) : [580.0, 380, 110, 25]
for (i, d) in lengths.enumerated() {
  g.saveGState()
  g.translateBy(x: d, y: gallery ? 1010 - Double(i) * 182 : 565 - Double(i) * 160)
  drawArm(
    g, reach: d, time: Double(i) * 2 + 0.4, speed: 0,
    style: gallery
      ? Style.allCases[i] : (CommandLine.arguments.contains("--tentacle") ? .tentacle : .snake))
  g.setFillColor(CGColor(gray: 0, alpha: 1))
  g.fillEllipse(in: CGRect(x: -2, y: -2, width: 4, height: 4))
  g.restoreGState()
}
try NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])!.write(
  to: URL(fileURLWithPath: CommandLine.arguments[1]))
