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
  case flock = "Flock"
  case coral = "Coral Snake"
  case whip = "Whip"
  case candyCane = "Candy Cane"
}

struct Smack {
  let point: Point
  let start: Double
  static let contact = 0.18
  static let duration = 0.68

  struct Phase {
    var strike = 0.0
    var windup = 0.0
    var recoil = 0.0
  }

  func phase(at time: Double, delay: Double = 0, strength: Double = 1) -> Phase {
    let age = time - start - delay
    let down = smooth((age - 0.08) / (Self.contact - 0.08))
    let release = age - Self.contact - 0.04
    return Phase(
      strike: strength * down * (1 - smooth(release / 0.26)),
      windup: strength * smooth(age / 0.08) * (1 - down),
      recoil: strength * smooth(release / 0.23) * (1 - smooth((release - 0.23) / 0.16)))
  }

  func impact(at time: Double) -> Double { (time - start - Self.contact) / 0.16 }

  static func drawImpact(_ g: CGContext, at point: Point, progress: Double, ink: CGColor) {
    guard (0..<1).contains(progress) else { return }
    g.setStrokeColor(ink)
    g.setLineCap(.round)
    g.setLineWidth(2.4 * (1 - progress))
    for angle in [0.42, 1.32, 2.4, 3.64, 5.5] {
      let ray = Point(x: cos(angle), y: sin(angle))
      g.move(to: point + ray * (9 + 22 * progress))
      g.addLine(to: point + ray * (20 + 11 * progress))
    }
    g.strokePath()
  }
}

private let reds = [
  0x42161c, 0x661f25, 0x842b2c, 0x99332e, 0xa83e35,
  0xd38a72, 0x944539, 0xe8ccba, 0xfff8eb, 0xbf705f,
].map(color)

private let coralColors = [
  0x180d11, 0x691321, 0xa41c20, 0xd42e22, 0xf64b30, 0xbd8126, 0xf6ce65, 0xffeaad, 0x100e16,
  0x812c4a,
].map(color)

func color(_ hex: Int) -> CGColor {
  CGColor(
    srgbRed: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
    blue: Double(hex & 255) / 255, alpha: 1)
}

struct Section {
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

// Local +x runs from the screen edge toward the pointer or recorded click.
func armSections(
  reach: Double, time: Double, speed: Double, bend: Double,
  snake: Bool, phase: Smack.Phase
) -> [Section] {
  let span = max(1, reach + 96)
  let strike = phase.strike
  // Slide the resting curl sideways when there isn't room behind the pointer.
  let near = 1 - smooth((span - 142) / 155)
  let pull = 128 + 36 * phase.windup + 18 * phase.recoil
  let rest = -pull * (1 - near) + near * 28
  let snout = snake ? 24.0 : 0.0
  let endX = rest * (1 - strike) - (54 + snout) * strike
  let endY = (115 * smooth(near * 1.6) + 24 * phase.windup * (1 - near)) * (1 - strike)
  let length = max(1, span + endX)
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
    let curve = bow + wave * pow(sin(.pi * t), 2) * blend + neck.offset(d)
    let y = (endY - loop * (1 - strike)) * smooth(t) + curve * (1 - 0.8 * strike)
    points.append(Point(x: t * length - span, y: y))
    radii.append(snake ? 12 + 4 * smooth(1 - t) : 11 + min(36, length * 0.085) * pow(1 - t, 1.18))
  }
  for i in 1...76 {
    let t = Double(i) / 76
    let angle = sweep * t * (1 - strike)
    let r = loop - (loop - (snake ? 40 : 20)) * smooth(t)
    let x = endX + r * sin(angle) + 54 * t * strike
    let y = endY + r * (strike - cos(angle))
    points.append(Point(x: x, y: y))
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
  return sections
}

func drawArm(
  _ g: CGContext, reach: Double, time: Double, speed: Double, bend: Double = 0,
  style: Style = .tentacle, phase: Smack.Phase = .init()
) {
  let snake = style == .coral
  let palette = snake ? coralColors : reds
  let sections = armSections(
    reach: reach, time: time, speed: speed, bend: bend, snake: snake, phase: phase)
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
    drawSnake(g, sections: sections, time: time, strike: phase.strike)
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

private func drawSnake(_ g: CGContext, sections: [Section], time: Double, strike: Double) {
  let palette = coralColors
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
      // Wrap each ring around the local tangent.
      func mark(_ width: Double, _ colors: [Int]) {
        func border(_ v: Double, _ side: Double) -> Point {
          let along = 4 * v * v + 2.6 * v * sin(ring * 2.3) + 0.7 * sin(v * 9 + ring)
          let taper = 0.94 + 0.22 * v * v
          let w = width * (taper + 0.10 * sin(v * 7 + ring * 3))
          return s.edge(v) + s.tangent * (along + side * w)
        }
        for (j, index) in colors.enumerated() {
          let low = [-1.0, -0.96, -0.79][j]
          let high = [1.0, 0.76, 0.36][j]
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
      mark(14, [5, 6, 7])
      mark(10, [8, 0])
      ring += 1
      nextRing += 46 + 5 * sin(ring * 2.7)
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
  g.rotate(by: atan2(head.tangent.y, head.tangent.x) + (0.32 + 0.08 * sin(time * 2)) * (1 - strike))
  func ellipse(_ index: Int, _ x: Double, _ y: Double, _ a: Double, _ b: Double) {
    g.setFillColor(palette[index])
    g.fillEllipse(in: CGRect(x: x - a, y: y - b, width: a * 2, height: b * 2))
  }
  let flick = pow(max(0, sin(time * 3.6)), 3) * (1 - strike)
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
    let cheek = 12.0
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
  headShape(1, 0)
  headShape(0.95, 6)
  headShape(0.85, 8)
  headShape(0.72, 0)
  for side in [-1.0, 1.0] {
    let y = 7.6 * side
    ellipse(1, 9, y, 4.6, 2.9)
    ellipse(5, 10, y, 2.5, 2.2)
    ellipse(8, 10, y, 2.1, 1.9)
    ellipse(7, 10.7, y - 0.7, 0.55, 0.55)
    ellipse(0, 19, side * 3, 1, 0.7)
    g.setStrokeColor(palette[8])
    g.setLineWidth(1)
    g.beginPath()
    g.move(to: Point(x: -9, y: side * 4))
    g.addQuadCurve(to: Point(x: 16, y: side * 3), control: Point(x: 4, y: side * 8))
    g.strokePath()
  }
}
