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

private let palette = [
  0x42161c, 0x661f25, 0x842b2c, 0x99332e, 0xa83e35,
  0xd38a72, 0x944539, 0xe8ccba, 0xfff8eb, 0xbf705f,
].map { hex in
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

// The origin is the pointer. Local +x runs from the chosen edge toward it.
func drawArm(_ g: CGContext, reach: Double, time: Double, speed: Double, bend: Double = 0) {
  let length = max(1, reach + 96)
  let loop = 37 + 2 * sin(time * 1.7) + 8 * speed
  let sweep = 4.9 + 0.28 * sin(time * 1.3) - 1.45 * speed
  var points = [Point]()
  var radii = [Double]()
  let count = max(36, Int(length / 3))
  for i in 0...count {
    let t = Double(i) / Double(count)
    let wave = sin(6.4 * t - 1.45 * time) * min(55, length * 0.083)
    // This cubic peaks one third of the way from the base and joins
    // the curl with a horizontal tangent.
    let bow = 6.75 * t * (1 - t) * (1 - t) * bend
    let y = -loop * smooth(t) + bow + wave * pow(sin(.pi * t), 2)
    points.append(Point(x: (t - 1) * length, y: y))
    radii.append(11 + min(36, length * 0.085) * pow(1 - t, 1.18))
  }
  for i in 1...76 {
    let t = Double(i) / 76
    let angle = sweep * t
    let r = loop - (loop - 20) * smooth(t)
    points.append(Point(x: r * sin(angle), y: -r * cos(angle)))
    radii.append(11 - 8.5 * t)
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
  g.setLineWidth(3.6)
  g.strokePath()
  oval(0, end.center, 4.25, 4.25)
  band(1, { $0.edge(-1) }, { $0.edge(1) })
  band(2, { $0.edge(-0.98) }, { $0.edge(0.76) })
  band(3, { $0.edge(-0.89) }, { $0.edge(0.41) })
  band(4, { $0.edge(-0.72) }, { $0.edge(-0.16) })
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
