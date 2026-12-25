import AppKit

struct Whip {
  let sections: [Section]
  let impact: Double
  let click: Point
  let bounds: CGRect

  init(_ motion: Motion, time: Double, smack: Smack?) {
    let phase = smack?.phase(at: time) ?? .init()
    self.init(
      root: motion.anchor,
      target: motion.center + ((smack?.point ?? motion.center) - motion.center) * phase.strike,
      time: time, bend: motion.bend, speed: motion.speed, smack: smack)
  }

  init(root: Point, target: Point, time: Double, bend: Double = 0, speed: Double = 0,
       smack: Smack? = nil) {
    let age = smack.map { time - $0.start } ?? Smack.duration
    let phase = smack?.phase(at: time) ?? .init()
    click = smack?.point ?? target
    impact = smack?.impact(at: time) ?? -1
    let axis = target - root
    let forward = axis * (1 / max(1, axis.length))
    let slack = 1 - phase.strike
    let scale: Double = min(1, axis.length / 300)
    let gap = scale * (52 * slack + 65 * phase.windup + 38 * phase.recoil)
    let length: Double = axis.length - gap
    // The handle stays rigid. Beyond the knot a fold runs down the thong,
    // accelerates as the leather thins and unwinds just before contact.
    let handle = min(188, length * 0.36)
    let span = length - handle
    let sweep = clamp(age / Smack.contact)
    let center = 0.53 + 0.39 * sweep * sweep - 0.39 * smooth((age - 0.22) / 0.29)
    let width = min(55, span * 0.135) * (1 - 0.42 * phase.strike)
    let loop = (1 - smooth((age - 0.125) / 0.055)) + smooth((age - 0.26) / 0.34)
    let curl = loop * (1 - speed * 0.66) * (1 + 0.28 * phase.windup)
    let wave = 0.9 + 0.1 * sin(time * 1.8)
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
      let x = d - 2.35 * u * fold * smooth((loop - 0.45) / 0.45)
      let bow = sin(.pi * t) * sin(.pi * t)
      var y = (bend - 0.84 * width * wave) * bow * slack
      y += 2.25 * fold * wave
      y += width * sin(t * 8 - time * 2) * 0.22 * t * slack
      y -= width * phase.recoil * sin(7 * t - 11 * age) * t
      let p = root + forward * x + forward.normal * y
      if let last = points.last { distances.append(distances.last! + (p - last).length) }
      points.append(p)
      area = area.union(CGRect(origin: p, size: .zero))
    }
    if (0..<1).contains(impact) { area = area.union(CGRect(origin: click, size: .zero)) }
    bounds = area.insetBy(dx: -40, dy: -40)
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
      let grip = 8.5 + 1.4 * smooth((d - handle + 40) / 36)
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
    for start in stride(from: 0, to: last, by: 22) {
      let piece = sections[max(0, start - 1)...min(last, start + 22)]
      func strip(_ bottom: Double, _ top: Double, _ tint: Int) {
        g.setFillColor(color(tint))
        g.beginPath()
        g.move(to: piece.first!.edge(bottom))
        for s in piece { g.addLine(to: s.edge(bottom)) }
        for s in piece.reversed() { g.addLine(to: s.edge(top)) }
        g.fillPath()
      }
      strip(-1, 1, 0x190e0c)
      strip(-0.78, 0.9, 0x522718)
      strip(-0.45, 0.78, 0x874124)
      strip(0.08, 0.65, 0xaf6137)
      strip(0.42, 0.57, 0xe2a56b)
      for i in start..<min(last, start + 22) {
        let s = sections[i]
        guard s.radius > 2.1 else { continue }
        let binding = abs(s.roll) < 9
        if binding || s.roll < -10 && s.roll > -17 {
          g.setStrokeColor(color(binding ? 0x351910 : 0x926034))
          g.setLineWidth(2.5)
          g.move(to: s.edge(-0.95))
          g.addLine(to: s.edge(0.95))
          g.strokePath()
          g.setStrokeColor(color(binding ? 0x92522d : 0xffdf92))
          g.setLineWidth(1)
          g.move(to: s.edge(-0.15))
          g.addLine(to: s.edge(0.72))
          g.strokePath()
        } else if i.isMultiple(of: 2) {
          for side in [-1.0, 1.0] {
            let a = s.edge(side * 0.92) - s.tangent * (s.radius * 0.53)
            for (offset, ink) in [(0.0, 0x38190e), (1.1, side > 0 ? 0xf1b676 : 0x9f5a36)] {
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
    Smack.drawImpact(g, at: click, progress: impact, ink: color(0xb67337))
  }
}
