import AppKit

struct Flock {
  struct Bird {
    let id: Int
    var center: Point
    var velocity = Point.zero
    var bank = 0.0
    var rollProgress = 1.0
    var rollSign = 1.0
    var scale = 0.16
    var beat = 0.0
    var exitDirection: Point?
    var exitTime = 0.0
    var bounds: CGRect {
      let r = 300 * scale + 2
      return CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)
    }
  }

  private(set) var birds = [Bird]()
  private var history = [(time: Double, point: Point)]()
  var regions: [CGRect] { birds.map(\.bounds) }

  // Start on the ray from the orbit through the padded screen boundary.
  private func arrival(_ focus: Point, _ direction: Point, _ size: CGSize) -> Point {
    func distance(_ x: Double, _ dx: Double, _ limit: Double) -> Double {
      if abs(dx) < 0.0001 { return .infinity }
      return ((dx > 0 ? limit + 72 : -72) - x) / dx
    }
    let dx = distance(focus.x, direction.x, size.width)
    let dy = distance(focus.y, direction.y, size.height)
    return focus + direction * min(dx, dy)
  }

  mutating func update(target: Point?, size: CGSize, time: Double, dt: Double) {
    let screen = CGRect(origin: .zero, size: size)
    if let target {
      let focus = Point(
        x: min(size.width - 74, max(74, target.x)), y: min(size.height - 74, max(74, target.y)))
      history.append((time, focus))
      history.removeAll { $0.time < time - 0.45 }
    } else {
      history.removeAll(keepingCapacity: true)
    }
    var next = [Bird]()
    for i in 0..<7 {
      let k = Double(i)
      let age = (time + k * 2.33).truncatingRemainder(dividingBy: 16)
      let active = target != nil && age < 10.5 + 1.6 * cos(k * 2.4)
      let existing = birds.first { $0.id == i }
      if !active && existing == nil { continue }
      let delay = 0.16 + 0.028 * k
      let focus = history.last { $0.time <= time - delay }?.point ?? history.first?.point ?? .zero
      let phase = 2 * Double.pi * k / 7
      let orbitRate = 0.96
      let angle = time * orbitRate + phase * 3 + 0.19 * sin(time * 1.47 + k)
      let radial = Point(x: cos(angle), y: sin(angle))
      var bird = existing ?? Bird(id: i, center: arrival(focus, radial, size))
      let cruising = 490 + 22 * k
      let desired: Point
      if active && bird.exitDirection == nil {
        // Steer toward a moving point on an ellipse. Limit pursuit speed even
        // for a jump across displays, and match the orbit's speed on arrival.
        let radius = 116 + 18 * sin(1.63 * time + k) + 17 * cos(k * 2.8)
        let orbit = Point(x: radial.x, y: radial.y * 0.83) * radius
        let tangent = Point(x: -radial.y, y: radial.x * 0.83) * (radius * orbitRate)
        let pursuit = (focus + orbit - bird.center) * 3.4 + tangent
        desired = pursuit * min(1, cruising / max(1, pursuit.length))
      } else {
        // Weave about the original departure tangent. Keeping the turn below
        // a quarter circle guarantees forward progress even on wide displays.
        let speed = bird.velocity.length
        let course = bird.exitDirection ?? (speed > 1 ? bird.velocity * (1 / speed) : radial)
        bird.exitDirection = course
        bird.exitTime += dt
        let side = i.isMultiple(of: 2) ? 1.0 : -1.0
        let turn = side * 0.98 * sin(bird.exitTime * (1.95 + 0.09 * k))
        let direction = course * cos(turn) + course.normal * sin(turn)
        let exitSpeed = max(cruising * 0.86, hypot(size.width, size.height) * 0.20)
        desired = direction * (speed + (exitSpeed - speed) * smooth(bird.exitTime / 1.15))
      }
      bird.velocity = bird.velocity + (desired - bird.velocity) * (1 - exp(-dt * 5.5))
      bird.center = bird.center + bird.velocity * dt
      if bird.exitDirection != nil && !screen.intersects(bird.bounds) { continue }

      // Start tucking just before a descending turn reverses direction.
      // Rotate about the beak-to-tail axis, keeping the silhouette upright.
      let v = bird.velocity
      let turn = -atan2(v.x, 32 + max(0, v.y))
      if bird.rollProgress == 1 && v.y < -35 && abs(bird.bank) > 0.44
        && turn * bird.bank < 0.22
      {
        bird.rollProgress = 0
        bird.rollSign = bird.bank > 0 ? 1 : -1
      }
      bird.rollProgress = min(1, bird.rollProgress + dt / 1.05)
      let tilt = max(-0.96, min(0.96, turn))
      let change = (tilt - bird.bank) * (1 - exp(-dt * 6))
      bird.bank += min(dt * 2.8, max(-dt * 2.8, change))
      bird.beat = time * (10.2 + 0.45 * k) + k * 2 + 0.8 * sin(time * 3 + k)
      bird.scale = 0.155 + 0.025 * cos(phase * 2) + 0.012 * sin(time + k)
      next.append(bird)
    }
    birds = next
  }

  func draw(_ g: CGContext) {
    for bird in birds {
      g.saveGState()
      g.translateBy(x: bird.center.x, y: bird.center.y)
      g.rotate(by: bird.bank)
      let dive = clamp(-bird.velocity.y / max(120, bird.velocity.length))
      g.scaleBy(x: bird.scale, y: bird.scale * (1 - 0.36 * dive))
      g.rotate(by: -0.26)
      g.scaleBy(x: 1, y: -1)
      g.translateBy(x: -226, y: -188)
      drawBird(
        g, beat: bird.beat, bank: bird.bank,
        roll: bird.rollSign * 2 * .pi * smooth(bird.rollProgress))
      g.restoreGState()
    }
  }
}

private let umber = color(0x904831)
private let parchment = color(0xf8e3b6)
private let turquoise = color(0x59b6d4)

// The body and tail use the coordinates of the supplied drawing. The wing
// joints move separately, with the outer feathers trailing the downstroke.
private func drawBird(_ g: CGContext, beat: Double, bank: Double, roll: Double) {
  g.setLineJoin(.round)
  g.setLineCap(.round)
  g.setStrokeColor(umber)
  g.setLineWidth(6)
  func p(_ x: Double, _ y: Double) -> Point { Point(x: x, y: y) }
  func fill(_ paint: CGColor = parchment) {
    g.closePath()
    g.setFillColor(paint)
    g.drawPath(using: .fillStroke)
  }
  let tuckAmount = pow(sin(roll * 0.5), 2)
  let depth = sin(roll)
  let span = cos(roll)
  func wing(_ side: Double) {
    // Project the two wings about the tilted body axis. The lifted wrists
    // travel across the breast as the near wing rolls toward the viewer.
    g.saveGState()
    defer { g.restoreGState() }
    let slope = 42.0 / 158.0
    let axis = 226 - 188 * slope
    let lift = 37 * depth
    g.concatenate(
      CGAffineTransform(
        a: span, b: 0, c: slope * (1 - span), d: 1, tx: axis * (1 - span) + lift, ty: 0))

    let left = side < 0
    let shoulder = left ? p(193, 164) : p(222, 153)
    let base = left ? p(236, 264) : p(285, 244)
    let tuck = max(tuckAmount, 0.38 * max(0, side * sin(bank)))
    let fold = tuck + (1 - tuck) * (1 - cos(beat + side * 0.11)) * 0.5
    let fan = tuck + (1 - tuck) * (1 - cos(beat - 0.54 + side * 0.11)) * 0.5
    let wrist =
      shoulder + p(side * (95 - 30 * fold - 9 * tuckAmount), -52 + 58 * fold + 20 * tuckAmount)
    let tip = wrist + p(side * (87 - 51 * fan - 25 * tuckAmount), -64 + 105 * fan + 30 * tuckAmount)
    let elbow = wrist + p(-side * 24, 39 - 10 * fold)
    // Cubic trailing edge shared by the silhouette and feather endpoints.
    let a = tip + p(side * (44 - 35 * fan), 127 - 66 * fan)
    let b = base + p(side * (left ? 133 : 97) * (1 - 0.55 * fan), left ? 73 : 12)
    func edge(_ t: Double) -> Point {
      let u = 1 - t
      return tip * (u * u * u) + a * (3 * u * u * t) + b * (3 * u * t * t) + base * (t * t * t)
    }
    g.move(to: shoulder)
    g.addLine(to: wrist)
    g.addQuadCurve(to: tip, control: wrist + (tip - wrist) * 0.55 + p(0, 7))
    g.addCurve(to: base, control1: a, control2: b)
    fill()
    g.setLineWidth(5)
    for j in 1...8 {
      let t = Double(j) / 9
      let start = wrist + (base - wrist) * pow(t, 1.45)
      let end = edge(t)
      g.move(to: start)
      g.addQuadCurve(to: end, control: (start + end) * 0.5 + p(0, side * 9))
      g.strokePath()
    }
    g.setLineWidth(5)
    g.move(to: shoulder)
    g.addLine(to: wrist)
    g.addQuadCurve(to: elbow, control: wrist + p(side * 6, 22))
    g.addQuadCurve(to: shoulder + p(0, 22), control: elbow + p(-side * 24, 15))
    fill(turquoise)
    g.setLineWidth(6)
  }
  let nearSide = depth > 0 ? -1.0 : 1.0
  wing(-nearSide)
  let crossing = abs(depth) > 0.32
  if !crossing { wing(nearSide) }
  // Tail and two trailing feet.
  g.move(to: p(264, 268))
  g.addCurve(to: p(275, 359), control1: p(278, 307), control2: p(279, 325))
  g.addCurve(to: p(341, 326), control1: p(282, 378), control2: p(329, 361))
  g.addQuadCurve(to: p(293, 267), control: p(303, 307))
  fill()
  for foot in [p(236, 260), p(255, 273)] {
    g.move(to: foot)
    g.addLine(to: foot + p(0, 39))
    g.addLine(to: foot + p(-29, 51))
    g.addLine(to: foot + p(-40, 45))
    g.move(to: foot + p(-29, 51))
    g.addLine(to: foot + p(-25, 57))
    g.strokePath()
  }
  g.move(to: p(184, 30))
  func curve(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) {
    g.addCurve(to: p(x, y), control1: p(a, b), control2: p(c, d))
  }
  curve(213, 68, 194, 43, 203, 61)
  curve(231, 121, 236, 73, 244, 99)
  curve(251, 158, 221, 149, 236, 153)
  curve(299, 278, 286, 163, 294, 220)
  curve(236, 268, 295, 318, 260, 273)
  curve(193, 125, 170, 233, 171, 169)
  curve(195, 70, 203, 106, 181, 103)
  g.addLine(to: p(184, 30))
  fill()
  g.move(to: p(206, 69))
  g.addLine(to: p(217, 69))
  g.saveGState()
  g.translateBy(x: -22 * tuckAmount, y: 0)
  g.move(to: p(217, 92))
  curve(223, 96, 206, 79, 229, 79)
  g.strokePath()
  g.restoreGState()
  if crossing { wing(nearSide) }
}
