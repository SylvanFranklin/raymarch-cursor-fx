import AppKit

struct CandyCane {
  let tip: Point
  let angle, length, radius, impact: Double
  let bounds: CGRect

  init(root: Point, target: Point, time: Double, smack: Smack?) {
    let phase = smack?.phase(at: time) ?? .init()
    let aim = target + ((smack?.point ?? target) - target) * phase.strike
    let axis = aim - root
    let scale = smooth(axis.length / 200)
    let gap = scale * (82 * (1 - phase.strike) + 24 * phase.windup + 18 * phase.recoil)
    let lift = scale * (40 * phase.windup + 23 * phase.recoil)
    let direction = axis * (1 / max(1, axis.length))
    tip = aim - direction * gap + direction.normal * lift
    let delta = tip - root
    radius = min(31, delta.length * 0.22)
    angle = atan2(delta.y, delta.x) + asin(2 * radius / max(1, delta.length))
    length = sqrt(max(0, delta.length * delta.length - 4 * radius * radius))
    impact = smack?.impact(at: time) ?? -1
    bounds = CGRect(origin: root, size: .zero).union(CGRect(origin: tip, size: .zero))
      .insetBy(dx: -130, dy: -130)
  }

  func draw(_ g: CGContext) {
    guard radius > 0.5 else { return }
    g.saveGState()
    g.translateBy(x: tip.x, y: tip.y)
    g.rotate(by: angle)
    let r = radius, w = r * 0.32, end = r * 0.6
    let arc = Double.pi * r
    // Run the same diagonal bands along the shaft, around the bend and down the hook.
    func point(_ s: Double, _ offset: Double) -> Point {
      if s < 0 { return Point(x: end + s, y: 2*r + offset) }
      if s > arc { return Point(x: end - (s - arc), y: -offset) }
      return Point(x: end + (r + offset) * sin(s/r), y: r + (r + offset) * cos(s/r))
    }
    func path(_ offset: Double) {
      g.move(to: point(-length-end, offset))
      g.addLine(to: point(0, offset))
      g.addArc(center: Point(x: end, y: r), radius: r + offset,
               startAngle: .pi/2, endAngle: -.pi/2, clockwise: true)
      g.addLine(to: point(arc+end, offset))
    }
    func line(_ y: Double, _ width: Double, _ ink: CGColor) {
      path(y)
      g.setStrokeColor(ink)
      g.setLineWidth(width)
      g.strokePath()
    }
    g.setLineCap(.round)
    g.setShadow(offset: CGSize(width: 1, height: -2), blur: 4, color: CGColor(gray: 0, alpha: 0.28))
    line(0, 2*w+1, color(0xa37678))
    g.setShadow(offset: .zero, blur: 0)
    line(0, 2*w, color(0xfffaf1))
    g.saveGState()
    path(0)
    g.setLineWidth(2*w)
    g.replacePathWithStrokedPath()
    g.clip()
    func ribbon(_ start: Double, _ width: Double, _ ink: Int) {
      g.beginPath()
      for i in 0...24 {
        let t = Double(i)/12
        let y = (i <= 12 ? t-0.5 : 1.5-t) * 2*w
        let s = start + y*0.85 + (i <= 12 ? 0 : width)
        let p = point(s, y)
        if i == 0 { g.move(to: p) } else { g.addLine(to: p) }
      }
      g.setFillColor(color(ink))
      g.fillPath()
    }
    var s = arc + end + 1.1*w
    while s > -length-end-5*w {
      ribbon(s, 1.38*w, 0xd70929)
      ribbon(s+1.86*w, 0.28*w, 0xef2342)
      s -= 3.55*w
    }
    g.restoreGState()
    for i in 1...6 {
      line(-w*(1-Double(i)*0.09), w*0.18, CGColor(gray: 0.09, alpha: Double(7-i)*0.048))
    }
    line(w*0.36, w*0.65, CGColor(gray: 1, alpha: 0.19))
    line(w*0.43, w*0.16, CGColor(gray: 1, alpha: 0.69))
    g.restoreGState()
    Smack.drawImpact(g, at: tip, progress: impact, ink: color(0xe81937))
  }
}
