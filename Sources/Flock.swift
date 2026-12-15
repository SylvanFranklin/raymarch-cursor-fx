import AppKit

struct Flock {
  struct Bird {
    let center: Point
    let heading, scale, beat, opacity: Double
    var bounds: CGRect {
      let r = 300 * scale + 2
      return CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)
    }
  }

  private(set) var birds = [Bird]()
  var regions: [CGRect] { birds.map(\.bounds) }

  init(_ motion: Motion, time: Double) {
    guard motion.extensionAmount > 0 else { return }
    let screen = CGRect(origin: .zero, size: motion.size)
    let amount = smooth(motion.extensionAmount)
    // Leave room for the far side of the orbit near the edges of a display.
    let inset = 74.0
    let focus = Point(
      x: min(motion.size.width - inset, max(inset, motion.tip.x)),
      y: min(motion.size.height - inset, max(inset, motion.tip.y)))
    for i in 0..<7 {
      let k = Double(i)
      let phase = 2 * Double.pi * k / 7
      let age = (time + k * 2.33).truncatingRemainder(dividingBy: 16)
      let stay = 11.8 + 2.0 * cos(k * 2.4)
      guard age < stay else { continue }

      // Peel away on a tangent. The turn slows as the bird travels farther
      // from the flock so its wingtips don't whip around the screen.
      func offset(_ dt: Double) -> Point {
        let t = time + dt
        let incoming = max(0, 1.95 - age - dt)
        let outgoing = max(0, age + dt - stay + 1.95)
        let flight = outgoing - incoming
        let orbit = t - flight + atan(flight * 1.8) / 1.8
        let angle = orbit * 1.14 + phase * 3 + 0.19 * sin(orbit * 1.47 + k)
        let radius = 116 + 18 * sin(1.63 * t + k) + 17 * cos(k * 2.8)
        let distance = radius + 165 * flight * flight + (1 - amount) * (420 + 38 * k)
        return Point(x: cos(angle) * distance, y: sin(angle) * distance * 0.83)
      }
      // Each bird catches up at a slightly different rate after a mouse move.
      let lag = (motion.trailingTip - motion.tip) * (0.17 + 0.05 * k)
      let center = focus + offset(0) + lag
      let velocity = offset(0.01) - offset(-0.01)
      let beat = time * (10.2 + 0.45 * k) + k * 2 + 0.8 * sin(time * 3 + k)
      let size = 0.155 + 0.025 * cos(phase * 2) + 0.012 * sin(time + k)
      let opacity = smooth(min(age, stay - age) / 0.65) * smooth(amount * 2)
      let bird = Bird(
        center: center, heading: atan2(velocity.y, velocity.x), scale: size, beat: beat,
        opacity: opacity)
      if screen.intersects(bird.bounds) { birds.append(bird) }
    }
  }

  func draw(_ g: CGContext) {
    for bird in birds {
      g.saveGState()
      g.translateBy(x: bird.center.x, y: bird.center.y)
      g.rotate(by: bird.heading - .pi / 2 - 0.26)
      g.scaleBy(x: bird.scale, y: -bird.scale)
      g.translateBy(x: -226, y: -188)
      g.setAlpha(bird.opacity)
      if bird.opacity < 1 { g.beginTransparencyLayer(auxiliaryInfo: nil) }
      drawBird(g, beat: bird.beat)
      if bird.opacity < 1 { g.endTransparencyLayer() }
      g.restoreGState()
    }
  }
}

private let umber = color(0x904831)
private let parchment = color(0xf8e3b6)
private let turquoise = color(0x59b6d4)

// The body and tail use the coordinates of the supplied drawing. The wing
// joints move separately, with the outer feathers trailing the downstroke.
private func drawBird(_ g: CGContext, beat: Double) {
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
  for side in [-1.0, 1.0] {
    let left = side < 0
    let shoulder = left ? p(193, 164) : p(222, 153)
    let base = left ? p(236, 264) : p(285, 244)
    let fold = (1 - cos(beat + side * 0.11)) * 0.5
    let fan = (1 - cos(beat - 0.54 + side * 0.11)) * 0.5
    let wrist = shoulder + p(side * (95 - 30 * fold), -52 + 58 * fold)
    let tip = wrist + p(side * (87 - 51 * fan), -64 + 105 * fan)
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
  g.move(to: p(217, 92))
  curve(223, 96, 206, 79, 229, 79)
  g.strokePath()
}
