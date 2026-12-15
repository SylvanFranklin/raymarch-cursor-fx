import AppKit

typealias Point = CGPoint
func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }
func * (a: Point, b: Double) -> Point { Point(x: a.x * b, y: a.y * b) }
extension CGPoint {
  var length: Double { hypot(x, y) }
  var normal: Point { Point(x: -y, y: x) }
}
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func smooth(_ x: Double) -> Double {
  let t = clamp(x)
  return t * t * (3 - 2 * t)
}

enum Style: String, CaseIterable {
  case tentacle = "Tentacle"
  case octopus = "Octopus"
  case coral = "Coral Snake"
  case python = "Green Tree Python"
  case milk = "Milk Snake"
  case snake = "California Kingsnake"
  case copper = "Copperhead"

  fileprivate var palette: [CGColor] {
    switch self {
    case .tentacle, .octopus: return reds
    case .snake: return browns
    case .coral: return coralColors
    case .python: return pythonColors
    case .milk: return milkColors
    case .copper: return copperColors
    }
  }
}

private let reds = [
  0x42161c, 0x661f25, 0x842b2c, 0x99332e, 0xa83e35,
  0xd38a72, 0x944539, 0xe8ccba, 0xfff8eb, 0xbf705f,
].map(color)

private let browns = [
  0x180f0d, 0x241713, 0x34211a, 0x472d21, 0x563829,
  0xb6a18c, 0xe0d5bf, 0xfff9ef, 0x0d0908, 0x662238,
].map(color)

private let coralColors = [
  0x180d11, 0x691321, 0xa41c20, 0xd42e22, 0xf64b30, 0xbd8126, 0xf6ce65, 0xffeaad, 0x100e16,
  0x812c4a,
].map(color)
private let milkColors = [
  0x210f14, 0x761e1b, 0x992c21, 0xc63d27, 0xe56540, 0xa68b72, 0xe7d1ad, 0xfff2cf, 0x170f14,
  0x7b2741,
].map(color)
private let pythonColors = [
  0x152e1c, 0x214423, 0x3d6b29, 0x588d30, 0x82ad39, 0xe1bc44, 0xe1edab, 0xfffce0, 0x102619,
  0x51213c,
].map(color)
private let copperColors = [
  0x321710, 0x77462d, 0xb77a52, 0xd49a70, 0xe6af81, 0x512113, 0x7b3924, 0x9c4d2c, 0x201211,
  0x542035,
].map(color)

private func color(_ hex: Int) -> CGColor {
  CGColor(
    srgbRed: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
    blue: Double(hex & 255) / 255, alpha: 1)
}

private struct Section {
  let center, tangent: Point
  let radius, roll: Double
  func edge(_ fraction: Double) -> Point { center + tangent.normal * (radius * fraction) }
  func surface(_ angle: Double) -> Point {
    edge(sin(max(-.pi / 2, min(.pi / 2, roll + angle))))
  }
}

// Shape the last two bends by distance from the curl. On long reaches
// this keeps the neck moving even where the main body wave has faded.
struct Neck {
  let span, amplitude: Double
  init(length: Double, time: Double, snake: Bool) {
    let phase = time * (snake ? 2.05 : 1.55)
    span = min(length, 304 + 32 * sin(phase))
    amplitude = min(1, pow(span / 255, 2)) * (38 + 8 * cos(phase))
  }
  func offset(_ d: Double) -> Double {
    guard d < span else { return 0 }
    let u = d / span
    return -amplitude * sin(2 * .pi * u) * sin(.pi * u)
  }
}

// The origin is the pointer. Local +x runs from the chosen edge toward it.
func drawArm(
  _ g: CGContext, reach: Double, time: Double, speed: Double, bend: Double = 0,
  style: Style = .tentacle, inward: Point = Point(x: 1, y: 0), emergence: Double = 1
) {
  if style == .octopus {
    let edge = Point(x: -reach - 96, y: 0) + inward * (112 * emergence)
    drawOctopus(
      g, edge: edge, inward: inward, time: time, speed: speed, bend: bend, emergence: emergence)
    return
  }
  let snake = style != .tentacle
  let palette = style.palette
  let length = max(1, reach + 96)
  let loop = (snake ? 48.0 : 37.0) + 2 * sin(time * 1.7) + 8 * speed
  let snakeSweep = 1.85 + 1.8 * smooth((length - 112) / 95)
  let sweep = (snake ? snakeSweep : 4.9) + 0.28 * sin(time * 1.3) - 1.45 * speed
  var points = [Point]()
  var radii = [Double]()
  let count = max(36, Int(length / 3))
  let neck = Neck(length: length, time: time, snake: snake)
  for i in 0...count {
    let t = Double(i) / Double(count)
    let wave =
      sin((snake ? min(16, 6 + length / 120) : 6.4) * t - (snake ? 2.25 : 1.45) * time)
      * min(55, length * 0.083)
    // This cubic peaks one third of the way from the base and joins
    // the curl with a horizontal tangent.
    let bow = 6.75 * t * (1 - t) * (1 - t) * bend
    let d = (1 - t) * length
    let blend = smooth(d / neck.span)
    let y = -loop * smooth(t) + bow + wave * pow(sin(.pi * t), 2) * blend + neck.offset(d)
    points.append(Point(x: (t - 1) * length, y: y))
    radii.append(snake ? 12 + 4 * smooth(1 - t) : 11 + min(36, length * 0.085) * pow(1 - t, 1.18))
  }
  for i in 1...76 {
    let t = Double(i) / 76
    let angle = sweep * t
    let r = loop - (loop - (snake ? 40 : 20)) * smooth(t)
    points.append(Point(x: r * sin(angle), y: -r * cos(angle)))
    radii.append(snake ? 12 - 3 * smooth(t) : 11 - 8.5 * t)
  }
  var sections = [Section]()
  // Measure roll from the curl so extra arc length in a deep bend
  // doesn't spin the cups around the tip.
  var distance = 0.0
  for i in 1...count { distance -= (points[i] - points[i - 1]).length }
  for i in points.indices {
    let delta = points[min(i + 1, points.count - 1)] - points[max(0, i - 1)]
    if i > 0 { distance += (points[i] - points[i - 1]).length }
    let roll =
      0.55 + 2.12 * sin(distance / min(85, length * 0.22 + 18) + 1 - time * 0.84)
    sections.append(
      Section(center: points[i], tangent: delta * (1 / delta.length), radius: radii[i], roll: roll))
  }
  func band(_ color: Int, _ lower: (Section) -> Point, _ upper: (Section) -> Point) {
    g.beginPath()
    g.move(to: lower(sections[0]))
    for s in sections { g.addLine(to: lower(s)) }
    for s in sections.reversed() { g.addLine(to: upper(s)) }
    g.closePath()
    g.setFillColor(palette[color])
    g.fillPath()
  }
  func oval(_ color: Int, _ p: Point, _ a: Double, _ b: Double) {
    g.setFillColor(palette[color])
    g.fillEllipse(in: CGRect(x: p.x - a, y: p.y - b, width: 2 * a, height: 2 * b))
  }
  let end = sections.last!
  g.setLineCap(.round)
  g.setLineJoin(.round)
  g.beginPath()
  g.move(to: sections[0].edge(-1))
  for s in sections { g.addLine(to: s.edge(-1)) }
  for s in sections.reversed() { g.addLine(to: s.edge(1)) }
  g.setStrokeColor(palette[0])
  g.setLineWidth(snake ? 2 : 3.6)
  g.strokePath()
  oval(0, end.center, 4.25, 4.25)
  band(1, { $0.edge(-1) }, { $0.edge(1) })
  band(2, { $0.edge(-0.98) }, { $0.edge(0.76) })
  band(3, { $0.edge(-0.89) }, { $0.edge(0.41) })
  band(4, { $0.edge(-0.72) }, { $0.edge(-0.16) })
  if snake {
    drawSnake(g, sections: sections, time: time, style: style)
    return
  }
  band(6, { $0.surface(-0.94) }, { $0.surface(0.94) })
  band(5, { $0.surface(-0.88) }, { $0.surface(0.8) })
  band(9, { $0.surface(0.46) }, { $0.surface(0.82) })
  oval(3, end.center, 2.5, 2.5)

  // Project two staggered rows onto the rolling surface. Cups turn
  // edge-on at the silhouette and disappear on the far side.
  for row in [-1.0, 1.0] {
    // Measure from the tip so stretching doesn't slide cups past it.
    var previous = end
    var spacing = row < 0 ? 0.0 : 0.48
    for next in sections.reversed().dropFirst() {
      defer { previous = next }
      let segment = next.center - previous.center
      let step = segment.length / ((next.radius + previous.radius) * 0.455)
      spacing += step
      if spacing < 1 { continue }
      spacing -= 1
      let t = 1 - spacing / step
      let s = Section(
        center: previous.center + segment * t,
        tangent: previous.tangent + (next.tangent - previous.tangent) * t,
        radius: previous.radius + (next.radius - previous.radius) * t,
        roll: previous.roll + (next.roll - previous.roll) * t)
      let angle = s.roll + row * 0.396
      let facing = cos(angle)
      if facing < 0.02 || s.radius < 4.4 { continue }
      let a = s.radius * 0.342
      let b = a * (0.24 + 0.76 * facing)
      let p = s.edge(sin(angle) * 1.055)
      g.saveGState()
      g.translateBy(x: p.x, y: p.y)
      g.rotate(by: atan2(s.tangent.y, s.tangent.x))
      oval(6, .zero, a + 0.85, b + 0.9)
      oval(7, .zero, a, b)
      oval(8, Point(x: 0, y: -b * 0.13), a * 0.97, b * 0.87)
      if a > 2.1 {
        oval(9, .zero, a * 0.48, b * 0.46)
        oval(6, Point(x: 0, y: b * 0.08), a * 0.34, b * 0.28)
      }
      g.restoreGState()
    }
  }
}

private func drawSnake(_ g: CGContext, sections: [Section], time: Double, style: Style) {
  let palette = style.palette
  // Work back from the head so the rings follow the spine through bends.
  var distance = 0.0
  var nextRing = 25.0
  var ring = 0.0
  var previous = sections.last!
  var nextScale = 0.0
  var row = 0
  let scales = CGMutablePath()
  g.saveGState()
  g.beginPath()
  g.move(to: sections[0].edge(-1))
  for s in sections { g.addLine(to: s.edge(-1)) }
  for s in sections.reversed() { g.addLine(to: s.edge(1)) }
  g.closePath()
  g.clip()
  for section in sections.reversed().dropFirst() {
    let delta = section.center - previous.center
    let step = delta.length
    func sample(_ at: Double) -> Section {
      let t = (at - distance) / step
      return Section(
        center: previous.center + delta * t,
        tangent: previous.tangent + (section.tangent - previous.tangent) * t,
        radius: previous.radius + (section.radius - previous.radius) * t, roll: 0)
    }
    if nextRing <= distance + step {
      let s = sample(nextRing)
      // Each band wraps around the local tangent. Vary its width across
      // the back to form hourglasses, narrow crossbars or nested rings.
      func mark(_ width: Double, _ colors: [Int], lo: Double = -1, hi: Double = 1) {
        func border(_ v: Double, _ side: Double) -> Point {
          let along = 4 * v * v + 2.6 * v * sin(ring * 2.3) + 0.7 * sin(v * 9 + ring)
          let taper = style == .copper ? 0.33 + 0.95 * abs(v) : 0.94 + 0.22 * v * v
          let w = width * (taper + 0.10 * sin(v * 7 + ring * 3))
          return s.edge(v) + s.tangent * (along + side * w)
        }
        for (j, index) in colors.enumerated() {
          let low = max(lo, [-1.0, -0.96, -0.79][j])
          let high = min(hi, [1.0, 0.76, 0.36][j])
          guard high > low else { continue }
          g.beginPath()
          g.move(to: border(low, -1))
          for i in 0...20 { g.addLine(to: border(low + (high - low) * Double(i) / 20, 1)) }
          for i in (0...20).reversed() {
            g.addLine(to: border(low + (high - low) * Double(i) / 20, -1))
          }
          g.closePath()
          g.setFillColor(palette[index])
          g.fillPath()
        }
      }
      switch style {
      case .snake: mark(5.7 + 1.5 * sin(4.3 * ring), [5, 6, 7])
      case .coral:
        mark(14, [5, 6, 7])
        mark(10, [8, 0])
      case .milk:
        mark(14, [8, 0])
        mark(5.5, [5, 6, 7])
      case .python:
        let side = Int(ring) % 2 == 0
        mark(1.8, [6, 7], lo: side ? -0.9 : -0.15, hi: side ? 0.12 : 0.8)
      case .copper:
        mark(16, [5, 6])
        mark(11, [6, 7])
      case .tentacle, .octopus: break
      }
      ring += 1
      nextRing += (style == .python ? 23 : style == .milk ? 57 : 46) + 5 * sin(ring * 2.7)
    }
    while nextScale <= distance + step {
      let s = sample(nextScale)
      for i in -3...3 {
        let v = (Double(i) + (row % 2 == 0 ? -0.25 : 0.25)) * 0.25
        let p = s.edge(v)
        scales.move(to: p + s.tangent * 1.4 - s.tangent.normal * 1.1)
        scales.addLine(to: p - s.tangent * 0.8)
        scales.addLine(to: p + s.tangent * 1.4 + s.tangent.normal * 1.1)
      }
      nextScale += 3.6
      row += 1
    }
    distance += step
    previous = section
  }
  g.addPath(scales)
  g.setStrokeColor(palette[8])
  g.setAlpha(0.18)
  g.setLineWidth(0.65)
  g.strokePath()
  g.restoreGState()

  let head = sections.last!
  g.saveGState()
  defer { g.restoreGState() }
  g.translateBy(x: head.center.x, y: head.center.y)
  g.rotate(by: atan2(head.tangent.y, head.tangent.x) + 0.32 + 0.08 * sin(time * 2))
  func ellipse(_ index: Int, _ x: Double, _ y: Double, _ a: Double, _ b: Double) {
    g.setFillColor(palette[index])
    g.fillEllipse(in: CGRect(x: x - a, y: y - b, width: a * 2, height: b * 2))
  }
  let flick = pow(max(0, sin(time * 3.6)), 3)
  if flick > 0.01 {
    let x = 23 + 15 * flick
    let y = 3 * sin(time * 24) * flick
    g.setStrokeColor(palette[9])
    g.setLineWidth(1.4)
    g.beginPath()
    g.move(to: Point(x: 17, y: 0))
    g.addLine(to: Point(x: x, y: y))
    for side in [-1.0, 1.0] {
      g.move(to: Point(x: x, y: y))
      g.addLine(to: Point(x: x + 7 * flick, y: y + side * 4 * flick))
    }
    g.strokePath()
  }
  // Narrow snout, jaw stripes and small lateral eyes.
  func headShape(_ inset: Double, _ index: Int) {
    g.beginPath()
    let cheek = style == .copper ? 16.0 : 12.0
    g.move(to: Point(x: -14, y: 0))
    for side in [-1.0, 1.0] {
      func p(_ x: Double, _ y: Double) -> Point { Point(x: x, y: side * y * inset) }
      if side < 0 {
        g.addCurve(to: p(0, cheek), control1: p(-13, 8), control2: p(-8, cheek))
        g.addCurve(to: p(24 * inset, 0), control1: p(12, 12), control2: p(24 * inset, 8))
      } else {
        g.addCurve(to: p(0, cheek), control1: p(24 * inset, 8), control2: p(12, 12))
        g.addCurve(to: p(-14, 0), control1: p(-8, cheek), control2: p(-13, 8))
      }
    }
    g.setFillColor(palette[index])
    g.fillPath()
  }
  let dark = style == .coral || style == .milk
  headShape(1, 0)
  headShape(0.95, style == .copper ? 3 : 6)
  headShape(0.85, dark ? 8 : 2)
  headShape(0.72, dark ? 0 : style == .copper ? 7 : 3)
  for side in [-1.0, 1.0] {
    let y = 7.6 * side
    ellipse(1, 9, y, 4.6, 2.9)
    ellipse(5, 10, y, 2.5, 2.2)
    ellipse(8, 10, y, 2.1, 1.9)
    ellipse(7, 10.7, y - 0.7, 0.55, 0.55)
    ellipse(0, 19, side * 3, 1, 0.7)
    g.setStrokeColor(palette[dark ? 8 : 4])
    g.setLineWidth(1)
    g.beginPath()
    g.move(to: Point(x: -9, y: side * 4))
    g.addQuadCurve(to: Point(x: 16, y: side * 3), control: Point(x: 4, y: side * 8))
    g.strokePath()
  }
}

private let ink = color(0x192d49)
private let sky = color(0xa7c7e2)
private let shade = color(0x7395b9)
private let foam = color(0xe6f5fa)

private func drawOctopus(
  _ g: CGContext, edge: Point, inward: Point, time: Double, speed: Double,
  bend: Double, emergence: Double
) {
  g.setLineJoin(.round)
  g.setLineCap(.round)
  func oval(_ center: Point, _ rx: Double, _ ry: Double, _ fill: CGColor, border: Double = 0) {
    g.setFillColor(fill)
    g.addEllipse(in: CGRect(x: center.x - rx, y: center.y - ry, width: 2 * rx, height: 2 * ry))
    if border > 0 {
      g.setStrokeColor(ink)
      g.setLineWidth(border)
      g.drawPath(using: .fillStroke)
    } else {
      g.fillPath()
    }
  }

  // Two pairs spread from behind the cheeks, each on its own wave cycle.
  let reach = edge.length
  let spread = smooth(reach / 160)
  for (index, rate) in [1.24, 1.79, 2.17, 1.51].enumerated() {
    let side = index.isMultiple(of: 2) ? -1.0 : 1.0
    let outer = index < 2
    let phase = time * rate + Double(index) * 1.9
    let root = edge + inward.normal * (side * (outer ? 44 : 24)) - inward * 14
    let gap = 22 + speed * 12
    let close = 1 - smooth(reach / 145)
    let end = Point(
      x: max((outer ? 51 : 68) - reach, -(outer ? 18 : gap)) + 6 * sin(phase),
      y: side * ((outer ? 49 : 16) + close * (outer ? 14 : 22) + 5 * cos(phase)))
    let count = max(32, Int(reach / 3))
    var points = [Point]()
    for i in 0...count {
      let t = Double(i) / Double(count)
      let envelope = sin(.pi * t) * (1 - smooth((t - 0.75) * 4))
      let wave = sin(min(23, 6 + reach / 54) * t - phase)
      let fan = side * (outer ? 27.0 : 7.0)
      let swing = envelope * (fan + wave * (outer ? 16 : 12)) * spread
      let bow = 6.75 * t * (1 - t) * (1 - t) * bend
      let lift = inward.normal * (side * envelope * close * (outer ? 17 : 6))
      points.append(root * (1 - t) + end * t + lift + Point(x: 0, y: swing + bow))
    }
    // Hook the tips away from the pointer.
    for i in 1...14 {
      let a = Double(i) / 14 * (2.2 + 0.65 * sin(phase))
      points.append(end + Point(x: 12 * sin(a), y: side * 12 * (1 - cos(a))))
    }
    var arm = [Section]()
    for i in points.indices {
      let delta = points[min(i + 1, points.count - 1)] - points[max(0, i - 1)]
      let t = Double(i) / Double(points.count - 1)
      arm.append(
        Section(
          center: points[i], tangent: delta * (1 / max(0.01, delta.length)),
          radius: 1 + 9 * pow(1 - t, 0.85), roll: 0))
    }
    g.move(to: arm[0].edge(-1))
    for s in arm { g.addLine(to: s.edge(-1)) }
    for s in arm.reversed() { g.addLine(to: s.edge(1)) }
    g.closePath()
    g.setFillColor(outer ? shade : sky)
    g.setStrokeColor(ink)
    g.setLineWidth(2)
    g.drawPath(using: .fillStroke)
    var previous = root
    for s in arm where s.radius > 3 && (s.center - previous).length > s.radius * 1.45 {
      let r = s.radius * 0.34
      oval(s.edge(-side * 0.35), r, r, foam, border: 0.8)
      previous = s.center
    }
  }

  g.saveGState()
  g.translateBy(x: edge.x, y: edge.y)
  g.rotate(by: atan2(inward.y, inward.x) - .pi / 2)
  let peek = (0.86 + 0.14 * smooth((reach - 30) / 65)) * emergence
  g.translateBy(x: 0, y: -54 + peek * (52 + 3 * sin(time * 1.65)))
  oval(.zero, 37, 50, sky, border: 2.6)
  oval(Point(x: -14, y: 35), 5, 3, foam)
  oval(Point(x: -22, y: 29), 2, 2, foam)
  let gaze = 3 * inward.y
  for x in [-11.0, 11.0] {
    oval(Point(x: x, y: 17), 5.5, 10, ink)
    oval(Point(x: x + gaze * 0.65 - 1, y: 21), 1.8, 2.6, foam)
    oval(Point(x: x * 2, y: 9), 4.5, 2, shade)
  }
  g.restoreGState()
}
