import AppKit

struct WhipHold {
  let button: Int
  let start: Double

  // A tap keeps the ordinary snap. A sustained press reaches full tension in one second.
  func power(at time: Double) -> Double { smooth((time - start - 0.10) / 0.90) }
}

struct Whip {
  let sections: [Section]
  let impact: Double
  let click: Point
  let bounds: CGRect
  let power: Double
  private let tension: Double
  private let scale: Double

  init(_ motion: Motion, time: Double, smack: Smack?, power: Double = 0) {
    self.init(size: motion.size, target: motion.tip, time: time, speed: motion.speed,
              extensionAmount: motion.extensionAmount, smack: smack, power: power)
  }

  init(size: CGSize, target: Point, time: Double, speed: Double = 0,
       extensionAmount: Double = 1, smack: Smack? = nil, power: Double = 0) {
    self.power = clamp(power)
    let age = smack.map { max(0, time - $0.start) } ?? 0
    let phase = smack?.phase(at: time) ?? .init()
    click = smack?.point ?? target
    impact = smack?.impact(at: time) ?? -1
    let w = size.width, h = size.height
    scale = min(1, min(w, h) / 480)
    let charge = self.power
    let release = age - Smack.contact
    tension = charge * (1 - smooth((release - 0.05) / 0.16))
    let carry = charge * smooth(release / 0.09) * (1 - smooth((release - 0.13) / 0.28))

    // Rotate a rigid, fully visible grip around its butt. The length and
    // angular limits leave room for the binding inside the bottom third.
    let root = Point(x: 0.10 * w, y: 0.10 * h)
    let handle = min(196, w * 0.16, h * 0.18)
    let aim = target + (click - target) * phase.strike
    let axis = aim - root
    let reach = axis.length
    let arc = min(0.61, 0.37 * h / max(1, reach))
    func swing(_ lag: Double) -> Double {
      let windup = smooth(age / (0.068 + 0.036 * lag))
        * (1 - smooth((age - 0.074 - 0.035 * lag) / 0.071))
      let follow = smooth((release - 0.035 * lag) / 0.10)
        * (1 - smooth((release - 0.11 - 0.06 * lag) / 0.18))
      let rebound = smooth((release - 0.20 - 0.045 * lag) / 0.11)
        * (1 - smooth((release - 0.31 - 0.035 * lag) / 0.15))
      return arc * (windup - 0.62 * follow + 0.18 * rebound)
    }

    // The tip hits the release point first. Momentum then carries a full
    // cast from the 10% pivot to the 90% mark on the display's longer side.
    let cast = w >= h
      ? Point(x: 0.90 * w, y: max(0.22 * h, min(0.82 * h, click.y)))
      : Point(x: max(0.22 * w, min(0.82 * w, click.x)), y: 0.90 * h)
    let castAngle = atan2(cast.y - root.y, cast.x - root.x)
    let heading = atan2(axis.y, max(handle * 0.6, axis.x))
    let cocked = 1.18 + 0.016 * sin(time * 25)
    let lift = charge * (1 - smooth(age / 0.13))
    let angle = (heading + swing(0)) * (1 - lift) + cocked * lift
    let gripAngle = min(1.65, max(-0.24, angle * (1 - carry) + castAngle * carry))
    let forward = Point(x: cos(gripAngle), y: sin(gripAngle))
    let collar = root + forward * handle
    let tipAngle = atan2(axis.y, axis.x) + swing(1)
    let gap = min(reach * 0.36, 52 * (1 - phase.strike) + 82 * phase.windup + 46 * phase.recoil)
    let tip = root + Point(x: cos(tipAngle), y: sin(tipAngle)) * (reach - gap)
    let span = (tip - collar).length
    let width = min(64, span * 0.15) * (1 - 0.48 * phase.strike)
    let sweep = clamp(age / Smack.contact)
    let center = 0.53 + 0.42 * sweep * sweep - 0.42 * smooth((age - 0.22) / 0.29)
    let loop = 1 - smooth((age - 0.125) / 0.055) + smooth((age - 0.26) / 0.34)
    let curl = loop * (1 - speed * 0.66 * (1 - phase.windup)) * (1 + 0.42 * phase.windup)
      * (1 - smooth(charge / 0.35) * (1 - smooth(age / Smack.contact)))
    let wave = 0.9 + 0.1 * sin(time * 1.8)
    let overlap = smooth((loop - 0.45) / 0.45) * smooth((span - 30) / 80)
    let direction = Point(x: cos(heading), y: sin(heading))
    // Bend back around the grip when aiming close to or behind the collar.
    let delta = tip - collar
    let along = delta.x * forward.x + delta.y * forward.y
    let turn = forward.normal * (handle * smooth(0.65 - along / max(1, handle)))
    let lead = collar + forward * max(span * 0.33, handle * 0.36) + turn * 0.30
    let tail = tip - direction * max(span * 0.30, handle * 0.30) + turn
    func curve(_ a: Point, _ b: Point, _ c: Point, _ d: Point, _ t: Double) -> Point {
      let u = 1 - t
      let first = a * (u * u * u) + b * (3 * u * u * t)
      return first + c * (3 * u * t * t) + d * (t * t * t)
    }

    // Gather the leather into an overhead loop. The wrist drives out first,
    // then each successive part of the loop unwinds toward the release point.
    let high = Point(x: w * 0.36, y: h * (0.81 + 0.015 * sin(time * 8)))
    let low = Point(x: w * 0.32, y: h * (0.34 + 0.018 * sin(time * 8 - 1)))
    let looseEnd = Point(x: w * (0.34 + 0.02 * sin(time * 9)), y: h * (0.55 + 0.03 * sin(time * 10)))
    func coil(_ t: Double) -> Point {
      if t < 0.34 {
        return curve(collar, collar + forward * (0.30 * h), high - Point(x: w * 0.19, y: 0),
                     high, t / 0.34)
      }
      if t < 0.72 {
        let out = Point(x: w * 0.29, y: 0)
        return curve(high, high + out, low + out, low, (t - 0.34) / 0.38)
      }
      return curve(low, low - Point(x: 0.26 * w, y: 0), Point(x: 0.10 * w, y: 0.72 * h),
                   looseEnd, (t - 0.72) / 0.28)
    }

    let visible = max(smooth(extensionAmount), phase.strike)
    let count = max(1, Int(visible * max(100, max(span, max(w, h) * max(tension, carry)) / 2)))
    var points = [root, collar]
    var distances = [0.0, handle]
    points.reserveCapacity(count + 2)
    distances.reserveCapacity(count + 2)
    var area = CGRect(origin: root, size: .zero).union(CGRect(origin: collar, size: .zero))
    for i in 1...count {
      let t = Double(i) / Double(count)
      let u = (t - center) * span / max(1, width)
      let envelope = smooth(t / 0.24) * smooth((1 - t) / 0.15)
      let fold = width * curl * exp(-0.5 * u * u) * envelope
      let bow = sin(.pi * t) * sin(.pi * t)
      var y = -0.84 * width * wave * bow * (1 - phase.strike)
      y += 2.25 * fold * wave
      y += width * sin(t * 8 - time * 2) * 0.22 * t * (1 - phase.strike)
      y -= width * phase.recoil * sin(7 * t - 11 * age) * t
      var p = curve(collar, lead, tail, tip, t)
      p = p - direction * (2.35 * u * fold * overlap) + direction.normal * y
      let pull = charge * (1 - smooth((age - 0.09 * t) / (Smack.contact - 0.09 * t)))
      if pull > 0 { p = p + (coil(t) - p) * pull }
      if carry > 0 { p = p + (collar + (cast - collar) * t - p) * carry }
      p = collar + (p - collar) * visible
      distances.append(distances.last! + (p - points.last!).length)
      points.append(p)
      area = area.union(CGRect(origin: p, size: .zero))
    }
    if (0..<1).contains(impact) { area = area.union(CGRect(origin: click, size: .zero)) }
    bounds = area.insetBy(dx: -78, dy: -78)
    let total = distances.last!
    // Sample by distance so the plaits stay evenly spaced around tight bends.
    let n = max(1, Int(total / 2))
    var index = 1
    var samples = [Section]()
    samples.reserveCapacity(n + 1)
    for i in 0...n {
      let d = total * Double(i) / Double(n)
      while index < distances.count - 1 && distances[index] < d { index += 1 }
      let a = points[index - 1], b = points[index]
      let tangent = (b - a) * (1 / max(0.0001, (b - a).length))
      let t = clamp((d - handle) / max(1, total - handle))
      let grip = 10.5 + 1.4 * smooth((d - handle + 40) / 36)
      var radius = d < handle ? grip : 1.6 + 7.5 * pow(1 - t, 1.55)
      radius += 2.7 * (1 - smooth((abs(d - handle) - 5) / 5))
      radius -= 0.9 * smooth((t - 0.86) / 0.07)
      samples.append(Section(center: a + tangent * (d - distances[index - 1]),
                     tangent: tangent, radius: radius * scale, roll: d - handle))
    }
    sections = samples
  }

  func draw(_ g: CGContext) {
    g.saveGState()
    defer { g.restoreGState() }
    g.setLineCap(.round)
    // Cap the visible end of the black grip with a rounded leather pommel.
    let butt = sections[0]
    g.setStrokeColor(color(0x07080b))
    g.setLineWidth(23 * scale)
    g.move(to: butt.center)
    g.addLine(to: butt.center + butt.tangent * (7 * scale))
    g.strokePath()
    // Paint in short overlapping lengths, preserving the over-under crossing.
    let last = sections.count - 1
    let collar = sections.firstIndex { $0.roll >= 0 } ?? last
    func paint(from start: Int, to end: Int, grip: Bool) {
      let piece = sections[max(0, start - 1)...end]
      func strip(_ bottom: Double, _ top: Double, _ tint: Int) {
        g.setFillColor(color(tint))
        g.beginPath()
        g.move(to: piece.first!.edge(bottom))
        for s in piece { g.addLine(to: s.edge(bottom)) }
        for s in piece.reversed() { g.addLine(to: s.edge(top)) }
        g.fillPath()
      }
      strip(-1, 1, grip ? 0x030406 : 0x190e0c)
      strip(-0.78, 0.9, grip ? 0x0e0f13 : 0x522718)
      strip(-0.45, 0.78, grip ? 0x191a20 : 0x874124)
      strip(0.08, 0.65, grip ? 0x2a2c32 : 0xaf6137)
      strip(0.42, 0.57, grip ? 0x565963 : 0xe2a56b)
      for i in start..<end {
        let s = sections[i]
        guard s.radius > 2.1 else { continue }
        let binding = abs(s.roll) < 9
        if binding || s.roll < -10 && s.roll > -17 || (5...9).contains(i) {
          g.setStrokeColor(color(binding ? 0x0b090a : 0x926034))
          g.setLineWidth(2.5)
          g.move(to: s.edge(-0.95))
          g.addLine(to: s.edge(0.95))
          g.strokePath()
          g.setStrokeColor(color(binding ? 0x5b5350 : 0xffdf92))
          g.setLineWidth(1)
          g.move(to: s.edge(-0.15))
          g.addLine(to: s.edge(0.72))
          g.strokePath()
        } else if i.isMultiple(of: 2) {
          for side in [-1.0, 1.0] {
            let a = s.edge(side * 0.92) - s.tangent * (s.radius * 0.53)
            let highlight = grip
              ? (side > 0 ? 0x777c86 : 0x373a40)
              : (side > 0 ? 0xf1b676 : 0x9f5a36)
            for (offset, ink) in [(0.0, grip ? 0x030406 : 0x38190e), (1.1, highlight)] {
              let shift = s.tangent * offset
              g.setStrokeColor(color(ink))
              g.setLineWidth(offset == 0 ? 1.25 : 0.65)
              g.move(to: a + shift)
              g.addQuadCurve(to: s.center + shift, control: s.edge(side * 0.6) + shift)
              g.strokePath()
            }
          }
        }
      }
    }
    // Keep the grip in front even if the cursor passes right over it.
    for range in [collar..<last, 0..<collar] {
      for start in stride(from: range.lowerBound, to: range.upperBound, by: 22) {
        paint(from: start, to: min(start + 22, range.upperBound), grip: start < collar)
      }
    }
    guard collar < last else { return }
    let tip = sections[last]
    let knot = sections[max(0, last - 7)]
    g.setStrokeColor(color(0x422416))
    g.setLineWidth(1)
    for spread in [-2.4, 0, 2.4] {
      g.move(to: knot.center)
      g.addQuadCurve(to: tip.center + tip.tangent.normal * spread,
                     control: tip.center - tip.tangent * 6)
      g.strokePath()
    }
    g.setLineWidth(3.5)
    g.move(to: knot.center)
    g.addLine(to: knot.center + knot.tangent * 2)
    g.strokePath()
    if tension > 0 {
      g.saveGState()
      g.setAlpha(0.9 * tension)
      g.setLineWidth(2.2 * scale)
      g.setStrokeColor(color(0xffbc45))
      g.move(to: sections[collar].edge(0.75))
      let head = collar + Int(Double(last - collar) * power)
      for s in sections[collar...head] { g.addLine(to: s.edge(0.75)) }
      g.strokePath()
      g.restoreGState()
    }
    if (0..<1).contains(impact) {
      g.translateBy(x: click.x, y: click.y)
      let size = 1.55 + power * 0.82
      g.scaleBy(x: size, y: size)
      Smack.drawImpact(g, at: .zero, progress: impact, ink: color(0xea902c))
    }
  }
}
