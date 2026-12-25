import AppKit

private let caneInk = color(0x48162f)

struct CandyCane {
  let tip: Point
  let angle, length, radius: Double
  let bounds: CGRect
  private let burst: (point: Point, progress: Double)?

  init(_ motion: Motion, time: Double, smack: Smack?) {
    // Leave room for the hook at rest. A strike still reaches the unadjusted click.
    let margin = min(108, motion.size.width / 2)
    let low = 1 - smooth((motion.tip.y - 50) / 110)
    let hover = Point(
      x: max(margin, min(motion.size.width - 24, motion.tip.x - 60 * low)),
      y: max(132, motion.tip.y))
    let root = motion.anchor
    self.init(root: root, target: root + (hover - root) * smooth(motion.extensionAmount),
              time: time, smack: smack)
  }

  init(root: Point, target: Point, time: Double, smack: Smack?) {
    let phase = smack?.phase(at: time) ?? .init()
    let aim = target + ((smack?.point ?? target) - target) * phase.strike
    let axis = aim - root
    let scale = smooth(axis.length / 200)
    let gap = scale * (88 * (1 - phase.strike) + 24 * phase.windup + 18 * phase.recoil)
    let lift = scale * (40 * phase.windup + 23 * phase.recoil)
    let direction = axis * (1 / max(1, axis.length))
    tip = aim - direction * gap + direction.normal * lift
    let delta = tip - root
    radius = min(33, delta.length * 0.22)
    angle = atan2(delta.y, delta.x) + asin(2 * radius / max(1, delta.length))
    length = sqrt(max(0, delta.length * delta.length - 4 * radius * radius))
    var area = CGRect(origin: root, size: .zero).union(CGRect(origin: tip, size: .zero))
      .insetBy(dx: -130, dy: -130)
    // Stars stay at the click while the cane springs back toward the moving pointer.
    let progress = smack?.impact(at: time) ?? -1
    if let smack, (0..<1).contains(progress) {
      burst = (smack.point, progress)
      area = area.union(CGRect(origin: smack.point, size: .zero).insetBy(dx: -64, dy: -64))
    } else {
      burst = nil
    }
    bounds = area
  }

  func draw(_ g: CGContext) {
    guard radius > 0.5 else { return }
    g.saveGState()
    g.translateBy(x: tip.x, y: tip.y)
    g.rotate(by: angle)
    let r = radius, w = r * 0.39, end = r * 0.65
    let arc = Double.pi * r
    func path() {
      g.move(to: Point(x: -length, y: 2 * r))
      g.addLine(to: Point(x: end, y: 2 * r))
      g.addArc(center: Point(x: end, y: r), radius: r,
               startAngle: .pi / 2, endAngle: -.pi / 2, clockwise: true)
      g.addLine(to: .zero)
    }
    // Measure the stripes along the bend, with a solid cherry-red cap at the tip.
    func point(_ s: Double, _ offset: Double) -> Point {
      if s < 0 { return Point(x: end + s, y: 2 * r + offset) }
      if s > arc { return Point(x: end - (s - arc), y: -offset) }
      return Point(x: end + (r + offset) * sin(s / r), y: r + (r + offset) * cos(s / r))
    }
    g.setLineCap(.round)
    path()
    g.setLineWidth(2 * w + 0.19 * r)
    g.setStrokeColor(caneInk)
    g.strokePath()
    path()
    g.setLineWidth(2 * w)
    g.replacePathWithStrokedPath()
    g.clip()

    let rect = CGRect(x: -length - 2 * w, y: -2 * w, width: length + end + r + 4 * w,
                      height: 2 * r + 4 * w)
    g.setFillColor(color(0xfffae9))
    g.fill(rect)
    g.setFillColor(color(0xff314c))
    let cap = arc + end - 1.55 * w
    var start = cap
    while start > -length - end - 4 * w {
      let width = start == cap ? 3.3 * w : 2.05 * w
      for i in 0...24 {
        let y = Double(i <= 12 ? i - 6 : 18 - i) * w / 4
        let s = start + y * 0.74 + (i <= 12 ? 0 : width)
        let p = point(s, y)
        if i == 0 { g.move(to: p) } else { g.addLine(to: p) }
      }
      g.closePath()
      start -= 4.25 * w
    }
    g.fillPath()

    // Subtract an offset copy of the silhouette to shade the whole rim in one pass.
    g.saveGState()
    g.translateBy(x: -w * 0.18, y: w * 0.36)
    path()
    g.replacePathWithStrokedPath()
    g.addRect(rect)
    g.setFillColor(CGColor(srgbRed: 0.51, green: 0, blue: 0.22, alpha: 0.22))
    g.drawPath(using: .eoFill)
    g.restoreGState()

    g.setStrokeColor(color(0xffffff))
    g.setLineWidth(w * 0.27)
    g.addArc(center: Point(x: end, y: r), radius: r + 0.55 * w,
             startAngle: 1.42, endAngle: 1.04, clockwise: true)
    g.strokePath()
    g.move(to: Point(x: -0.43 * w, y: 0.4 * w))
    g.addQuadCurve(to: Point(x: 0.24 * w, y: 0.59 * w), control: Point(x: -0.24 * w, y: 0.65 * w))
    g.strokePath()
    g.restoreGState()

    if let burst { drawStars(g, at: burst.point, progress: burst.progress) }
  }

  private func drawStars(_ g: CGContext, at point: Point, progress: Double) {
    g.saveGState()
    g.translateBy(x: point.x, y: point.y)
    g.rotate(by: angle)
    g.setLineJoin(.round)
    g.setStrokeColor(caneInk)
    g.setFillColor(color(0xffd434))
    let distance = 20 + 31 * progress * (2 - progress)
    let scale = (0.7 + 0.3 * smooth(progress / 0.18)) * (1 - smooth((progress - 0.35) / 0.65))
    for (direction, size) in [(2.45, 11.0), (3.85, 6.5), (5.22, 9.0)] {
      let center = Point(x: cos(direction), y: sin(direction)) * distance
      for i in 0..<10 {
        let a = Double(i) * .pi / 5 + direction + progress * 0.75
        let r = size * scale * (i.isMultiple(of: 2) ? 1 : 0.48)
        let p = center + Point(x: cos(a), y: sin(a)) * r
        if i == 0 { g.move(to: p) } else { g.addLine(to: p) }
      }
      g.closePath()
      g.setLineWidth(2 * scale)
      g.drawPath(using: .fillStroke)
    }
    g.restoreGState()
  }
}
