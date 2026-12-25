import AppKit

struct Whip {
  let sections: [Section]
  let impact: Double
  let click: Point
  let bounds: CGRect

  init(_ motion: Motion, time: Double, smack: Smack?) {
    self.init(root: motion.anchor, target: motion.center, time: time,
              bend: motion.bend, speed: motion.speed, smack: smack)
  }

  init(root: Point, target: Point, time: Double, bend: Double = 0, speed: Double = 0,
       smack: Smack? = nil) {
    let age = smack.map { time - $0.start } ?? Smack.duration
    let phase = smack?.phase(at: time) ?? .init()
    click = smack?.point ?? target
    impact = smack?.impact(at: time) ?? -1
    let axis = target + (click - target) * phase.strike - root
    let forward = axis * (1 / max(1, axis.length))
    let slack = 1 - phase.strike
    // For short reaches pivot near the screen edge and spend more of the
    // windup moving sideways, so the lash doesn't disappear behind the edge.
    let near = 1 - smooth((axis.length - 150) / 260)
    let pivot = min(96, axis.length * 0.56) * near
    let wrist = root + forward * pivot
    let gap = 52 * slack * min(1, axis.length / 300)
      + (82 * phase.windup + 46 * phase.recoil) * (1 - near)
    let length: Double = axis.length - gap
    // The handle stays rigid. Beyond the knot a fold runs down the thong,
    // accelerates as the leather thins and unwinds just before contact.
    let handle = min(224, length * 0.84, 112 + max(0, length - 112) * 0.36)
    let span = length - handle
    let sweep = clamp(age / Smack.contact)
    let center = 0.53 + 0.42 * sweep * sweep - 0.42 * smooth((age - 0.22) / 0.29)
    let width = min(64, span * 0.15) * (1 - 0.48 * phase.strike)
    let loop = (1 - smooth((age - 0.125) / 0.055)) + smooth((age - 0.26) / 0.34)
    let curl = loop * (1 - speed * 0.66 * (1 - phase.windup)) * (1 + 0.42 * phase.windup)
    let wave = 0.9 + 0.1 * sin(time * 1.8)
    let arc = min(0.58 + 0.25 * near, 292 / max(1, axis.length))
    let overlap = smooth((loop - 0.45) / 0.45) * smooth((span - 30) / 80)
    let release = age - Smack.contact
    // Each part of the lash follows the grip a little later. The final wave
    // straightens at contact, then swings through and rebounds more gently.
    func swing(_ t: Double) -> Double {
      let lag = smooth(t)
      let windup = smooth(age / (0.068 + 0.036 * lag))
        * (1 - smooth((age - 0.074 - 0.035 * lag) / 0.071))
      let follow = smooth((release - 0.035 * lag) / 0.10)
        * (1 - smooth((release - 0.11 - 0.06 * lag) / 0.18))
      let rebound = smooth((release - 0.20 - 0.045 * lag) / 0.11)
        * (1 - smooth((release - 0.31 - 0.035 * lag) / 0.15))
      return arc * (windup - 0.62 * follow + 0.18 * rebound)
    }
    let count = max(100, Int(length / 2))
    var points = [Point]()
    var distances = [0.0]
    var area = CGRect(origin: root, size: .zero)
    for i in 0...count {
      let d = length * Double(i) / Double(count)
      let t = clamp((d - handle) / max(1, span))
      let u = (t - center) * span / max(1, width)
      let envelope = smooth(t / 0.24) * smooth((1 - t) / 0.15)
      let fold = width * curl * exp(-0.5 * u * u) * envelope
      let x = d - 2.35 * u * fold * overlap
      let bow = sin(.pi * t) * sin(.pi * t)
      var y = (bend - 0.84 * width * wave) * bow * slack
      y += 2.25 * fold * wave
      y += width * sin(t * 8 - time * 2) * 0.22 * t * slack
      y -= width * phase.recoil * sin(7 * t - 11 * age) * t
      let angle = smack == nil ? 0 : swing(t)
      let direction = forward * cos(angle) + forward.normal * sin(angle)
      let p = wrist + direction * (x - pivot) + direction.normal * y
      if let last = points.last { distances.append(distances.last! + (p - last).length) }
      points.append(p)
      area = area.union(CGRect(origin: p, size: .zero))
    }
    if (0..<1).contains(impact) { area = area.union(CGRect(origin: click, size: .zero)) }
    bounds = area.insetBy(dx: -52, dy: -52)
    let total = distances.last!
    // Sample by distance so the plaits stay evenly spaced around tight bends.
    let n = max(1, Int(total / 2))
    var index = 1
    var samples = [Section]()
    for i in 0...n {
      let d = total * Double(i) / Double(n)
      while index < count && distances[index] < d { index += 1 }
      let a = points[index - 1], b = points[index]
      let tangent = (b - a) * (1 / max(0.0001, (b - a).length))
      let t = clamp((d - handle) / max(1, total - handle))
      let grip = 10.5 + 1.4 * smooth((d - handle + 40) / 36)
      var radius = d < handle ? grip : 1.6 + 7.5 * pow(1 - t, 1.55)
      radius += 2.7 * (1 - smooth((abs(d - handle) - 5) / 5))
      radius -= 0.9 * smooth((t - 0.86) / 0.07)
      samples.append(Section(center: a + tangent * (d - distances[index - 1]),
                     tangent: tangent, radius: radius, roll: d - handle))
    }
    sections = samples
  }

  func draw(_ g: CGContext) {
    g.saveGState()
    defer { g.restoreGState() }
    g.setLineCap(.round)
    // Paint in short overlapping lengths, preserving the over-under crossing.
    let last = sections.count - 1
    let collar = sections.firstIndex { $0.roll >= 0 } ?? last
    var start = 0
    while start < last {
      let grip = start < collar
      let end = min(start + 22, grip ? collar : last)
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
        if binding || s.roll < -10 && s.roll > -17 {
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
      start = end
    }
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
    if (0..<1).contains(impact) {
      g.translateBy(x: click.x, y: click.y)
      g.scaleBy(x: 1.55, y: 1.55)
      Smack.drawImpact(g, at: .zero, progress: impact, ink: color(0xea902c))
    }
  }
}
