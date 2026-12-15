import AppKit

private let ink = color(0x1b2b45)
private let wash = color(0x9db4cc)
private let shadow = color(0x637e9c)

// Sample the same sliding perimeter as the other effects, but give each
// arm its own entry point and inward direction, including around corners.
struct OctopusEntry {
  let edge, inward: Point
  init(_ path: Perimeter, _ position: Double) {
    // Project from the moving perimeter along the eased direction. Clamping
    // to the screen would pin every entry to one point throughout the arc.
    let span = min(340, min(path.size.width, path.size.height) * 0.5)
    inward = path.inward(at: position, span: span)
    edge = path.point(position) + inward * path.radius
  }
}

private let curlSteps = 32

struct Octopus {
  struct Smack {
    let point: Point
    let start: Double
    static let contact = 0.18
    static let duration = 0.68
  }
  private var impact: (point: Point, progress: Double)?
  private let head: OctopusEntry
  let peek: Double
  private let sway: Double
  private(set) var arms = [[Point]]()
  private(set) var followers = 0
  private(set) var regions = [CGRect]()

  init(_ motion: Motion, time: Double, smack: Smack? = nil) {
    let path = Perimeter(size: motion.size)
    let amount = smooth(motion.extensionAmount)
    head = OctopusEntry(path, motion.position)
    sway = 0.09 * sin(time * 0.83)
    peek = amount * (116 + 31 * sin(time * 0.91) + 10 * sin(time * 1.57))
    regions.append(CGRect(origin: head.edge, size: .zero).insetBy(dx: -180, dy: -180))

    if let smack {
      let progress = (time - smack.start - Smack.contact) / 0.16
      if (0...1).contains(progress) {
        impact = (smack.point, progress)
        regions.append(CGRect(origin: smack.point, size: .zero).insetBy(dx: -36, dy: -36))
      }
    }
    let scale = min(1, min(path.size.width, path.size.height) / 780)
    let tide = sin(time * 0.246)
    for i in 0..<8 {
      let k = Double(i)
      let side = i.isMultiple(of: 2) ? 1.0 : -1.0
      let phase = time * (1.12 + k * 0.147) + 4.17 * k
      // A slow shared tide brings the whole group in and out. Independent
      // cycles let individual arms withdraw and return between those peaks.
      let pulse = sin(phase * 0.44) + 0.48 * sin(phase * 0.73)
      // Keep the second follower nearby through most of the cycle.
      let presence = 0.55 + tide * 1.52 + pulse + (4 - k) * 0.11
      let visible = i == 0 ? 1 : smooth(presence * (i == 1 ? 1.8 : 1))
      var extensionFraction = visible * amount
      var strike = 0.0
      var windup = 0.0
      var recoil = 0.0
      var aim = motion.tip
      if let smack, i < 2 {
        let strength = smooth((visible - 0.65) / 0.25)
        let age = time - smack.start - k * 0.055
        // Lift the curl, snap it open across the original click, then recoil.
        let down = smooth((age - 0.08) / (Smack.contact - 0.08))
        let release = age - Smack.contact - 0.04
        strike = strength * down * (1 - smooth(release / 0.26))
        windup = strength * smooth(age / 0.08) * (1 - down)
        recoil = strength * smooth(release / 0.23) * (1 - smooth((release - 0.23) / 0.16))
        aim = motion.tip + (smack.point - motion.tip) * strike
        extensionFraction += (1 - extensionFraction) * strike
      }
      guard extensionFraction > 0 else { continue }
      let spacing = 110 + 141 * Double(i / 2) + 23 * sin(phase * 0.32)
      let entry = OctopusEntry(path, motion.position + side * spacing * scale)
      let root = entry.edge - entry.inward * 24
      let target: Point
      let radius: Double
      let sweep: Double
      if i < 2 {
        followers += 1
        // Hold the whole curl short of the pointer. At contact the final
        // segment uncoils straight toward the click, landing tip first.
        let reach = aim - root
        let gap = 92 + 22 * k + 9 * sin(phase) + 15 * motion.speed
        let rest = min(reach.length * 0.56, gap + 32 * windup + 17 * recoil)
        let setback = rest * (1 - strike) + min(38, reach.length * 0.35) * strike
        target = aim - reach * (setback / max(1, reach.length))
        radius = (28 + 5 * k + 3 * sin(phase) + 9 * windup) * (1 - strike)
        sweep = 2.52 + 0.68 * cos(phase * 0.83) - motion.speed
      } else {
        // Incommensurate periods give each tip a wandering destination.
        let depth = 202 + 90 * sin(phase * 0.39) + 48 * cos(phase * 0.71)
        let drift = 84 * sin(phase * 0.34) + 53 * cos(phase * 0.61)
        var p = entry.edge + (entry.inward * depth + entry.inward.normal * drift) * scale
        p.x = min(path.size.width - 48, max(48, p.x))
        p.y = min(path.size.height - 48, max(48, p.y))
        // Pull wandering curls back toward their entry when the cursor passes.
        let clearance = smooth(((p - motion.tip).length - 135) / 115)
        target = p + (entry.edge - p) * (0.72 * (1 - clearance))
        radius = 23 + 9 * sin(phase * 0.9)
        let space = smooth(((target - motion.tip).length - 60) / 65)
        sweep = 0.4 + space * (2.65 + 1.66 * sin(phase * 0.63))
      }
      let axis = target - root
      let direction = axis * (1 / max(1, axis.length))
      let lateral = direction.normal * (-side)
      let length = axis.length
      let count = max(36, Int(length / 3))
      var points = [Point]()
      let bow = i < 2 ? 0.45 * motion.bend : 0
      for j in 0...count {
        let t = Double(j) / Double(count)
        let envelope = pow(sin(.pi * t), 2)
        let wave = sin(t * min(26, 5 + length / 55) - phase)
        // Bend inward without compressing the waves along the arm.
        let across = entry.inward.x * lateral.x + entry.inward.y * lateral.y
        let turn = lateral * (across * min(100, length * 0.45) * 4 * t * (1 - t) * (1 - t))
        let wobble = envelope * (wave * min(27, length * 0.091) + 10 * sin(phase * 0.53))
        let whip = envelope * t * (68 * windup - 26 * strike + 32 * recoil)
        let offset =
          lateral * (radius * smooth(t) + wobble * (1 - 0.8 * strike) + whip) + direction.normal
          * (bow * envelope)
        let point = root + (axis * t + turn + offset) * extensionFraction
        points.append(point)
      }
      for j in 1...curlSteps {
        let t = Double(j) / Double(curlSteps)
        let angle = sweep * t
        let curl = (lateral * cos(angle) + direction * sin(angle)) * (radius * (1 - 0.36 * t * t))
        let flick = (aim - target) * (t * strike)
        points.append(root + (axis + curl + flick) * extensionFraction)
      }
      arms.append(points)
      let bounds = points.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
      regions.append(bounds.insetBy(dx: -14, dy: -14))
    }
  }

  func draw(_ g: CGContext) {
    g.saveGState()
    g.setLineJoin(.round)
    g.setLineCap(.round)
    for points in arms.reversed() { drawTentacle(g, points) }
    g.saveGState()
    g.translateBy(x: head.edge.x, y: head.edge.y)
    g.rotate(by: atan2(head.inward.y, head.inward.x) - .pi / 2 + sway)
    g.translateBy(x: -132, y: peek + 148)
    g.scaleBy(x: 1, y: -1)
    drawHead(g)
    g.restoreGState()
    if let impact {
      g.setStrokeColor(ink)
      g.setLineWidth(2.4 * (1 - impact.progress))
      for angle in [0.42, 1.32, 2.4, 3.64, 5.5] {
        let ray = Point(x: cos(angle), y: sin(angle))
        g.move(to: impact.point + ray * (9 + 22 * impact.progress))
        g.addLine(to: impact.point + ray * (20 + 11 * impact.progress))
      }
      g.strokePath()
    }
    g.restoreGState()
  }
}

// Coordinates follow the silhouette in the reference, from crown to waterline.
private func drawHead(_ g: CGContext) {
  let outline = CGMutablePath()
  outline.move(to: Point(x: 112, y: 326))
  func curve(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) {
    outline.addCurve(
      to: Point(x: x, y: y), control1: Point(x: a, y: b), control2: Point(x: c, y: d))
  }
  curve(100, 266, 137, 286, 96, 287)
  curve(93, 215, 97, 247, 135, 225)
  curve(89, 181, 69, 209, 92, 189)
  curve(128, 161, 80, 142, 117, 139)
  curve(146, 201, 134, 174, 165, 162)
  curve(166, 250, 124, 231, 165, 215)
  curve(160, 326, 170, 276, 146, 286)
  outline.closeSubpath()
  g.addPath(outline)
  g.setFillColor(wash)
  g.fillPath()
  g.saveGState()
  g.addPath(outline)
  g.clip()
  g.beginPath()
  g.move(to: Point(x: 109, y: 142))
  g.addCurve(
    to: Point(x: 136, y: 200), control1: Point(x: 115, y: 177), control2: Point(x: 160, y: 165))
  g.addCurve(
    to: Point(x: 146, y: 288), control1: Point(x: 112, y: 239), control2: Point(x: 178, y: 215))
  g.addLine(to: Point(x: 135, y: 330))
  g.addLine(to: Point(x: 185, y: 330))
  g.addLine(to: Point(x: 185, y: 140))
  g.setFillColor(shadow)
  g.fillPath()
  g.restoreGState()
  g.addPath(outline)
  g.setLineWidth(2.5)
  g.setStrokeColor(ink)
  g.strokePath()
  for (x, y, angle) in [(124.0, 263.0, -0.31), (146.0, 257.0, -0.16)] {
    g.saveGState()
    g.translateBy(x: x, y: y)
    g.rotate(by: angle)
    g.setFillColor(shadow)
    g.addEllipse(in: CGRect(x: -6, y: -14, width: 12, height: 28))
    g.setLineWidth(2)
    g.drawPath(using: .fillStroke)
    g.setFillColor(ink)
    g.fillEllipse(in: CGRect(x: -2, y: -10, width: 5, height: 19))
    g.restoreGState()
  }
}

private func drawTentacle(_ g: CGContext, _ points: [Point]) {
  var sections = [Section]()
  var distance = 0.0
  let thickness = min(1, (points[points.count - 1 - curlSteps] - points[0]).length / 66)
  for i in points.indices {
    let delta = points[min(i + 1, points.count - 1)] - points[max(0, i - 1)]
    if i > 0 { distance += (points[i] - points[i - 1]).length }
    let t = Double(i) / Double(points.count - 1)
    let radius = (1.0 + 8.5 * pow(1 - t, 0.86)) * thickness
    sections.append(
      Section(
        center: points[i], tangent: delta * (1 / max(0.001, delta.length)), radius: radius,
        roll: sin(distance / 54)))
  }
  func ribbon(_ lower: (Section) -> Double, _ upper: (Section) -> Double) {
    g.beginPath()
    g.move(to: sections[0].edge(lower(sections[0])))
    for s in sections { g.addLine(to: s.edge(lower(s))) }
    for s in sections.reversed() { g.addLine(to: s.edge(upper(s))) }
    g.closePath()
  }
  ribbon({ _ in -1 }, { _ in 1 })
  g.setFillColor(shadow)
  g.fillPath()
  ribbon({ _ in -1 }, { 0.23 + 0.64 * $0.roll })
  g.setFillColor(wash)
  g.fillPath()
  ribbon({ _ in -1 }, { _ in 1 })
  g.setStrokeColor(ink)
  g.setLineWidth(1.85)
  g.strokePath()
  var previous = points[0]
  for s in sections where s.radius > 2.6 && (s.center - previous).length > s.radius * 1.3 {
    let r = s.radius * (0.31 + 0.08 * s.roll)
    let p = s.edge(-0.43 + 0.24 * s.roll)
    g.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    g.setLineWidth(0.92)
    g.drawPath(using: .fillStroke)
    previous = s.center
  }
}
