import AppKit

private let ink = color(0x1b2b45)
private let wash = color(0x9db4cc)
private let shadow = color(0x637e9c)

extension Drawing {
  func drawOctopus(_ g: CGContext) {
    let octopus = frame.octopus
    g.saveGState()
    g.setLineJoin(.round)
    g.setLineCap(.round)
    withElements(octopus.limbs, of: cfx_Limb.self) { limbs in
      for arm in limbs.prefix(Int(octopus.count)).reversed() {
        g.beginPath()
        contour(g, arm.outline, ribbon: true)
        g.setFillColor(shadow)
        g.fillPath()
        contour(g, arm.wash, ribbon: true)
        g.setFillColor(wash)
        g.fillPath()
        contour(g, arm.outline, ribbon: true)
        g.setStrokeColor(ink)
        g.setLineWidth(1.85)
        g.strokePath()
        for cup in cups[arm.cups.range] {
          let p = cup.center, r = cup.a
          g.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
          g.setLineWidth(0.92)
          g.drawPath(using: .fillStroke)
        }
      }
    }
    g.saveGState()
    g.translateBy(x: octopus.head.x, y: octopus.head.y)
    g.rotate(by: octopus.angle)
    g.translateBy(x: -132, y: octopus.peek + 148)
    g.scaleBy(x: 1, y: -1)
    drawHead(g)
    g.restoreGState()
    frame.impact.draw(g, ink: ink)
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
