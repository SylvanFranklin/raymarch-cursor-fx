import AppKit

private let caneInk = color(0x48162f)

extension Drawing {
  func drawCane(_ g: CGContext) {
    let cane = frame.cane
    let r = cane.radius, w = cane.width, end = cane.end, length = cane.length
    guard r > 0.5 else { return }
    g.saveGState()
    g.translateBy(x: cane.tip.x, y: cane.tip.y)
    g.rotate(by: cane.angle)
    func path() {
      g.move(to: Point(x: -length, y: 2 * r))
      g.addLine(to: Point(x: end, y: 2 * r))
      g.addArc(center: Point(x: end, y: r), radius: r,
               startAngle: .pi / 2, endAngle: -.pi / 2, clockwise: true)
      g.addLine(to: .zero)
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
    for stripe in surfaces { contour(g, stripe.vertices) }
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

    guard cane.star_width > 0 else { return }
    g.saveGState()
    g.translateBy(x: cane.burst.x, y: cane.burst.y)
    g.rotate(by: cane.angle)
    g.setLineJoin(.round)
    g.setStrokeColor(caneInk)
    g.setFillColor(color(0xffd434))
    g.setLineWidth(cane.star_width)
    withElements(cane.stars, of: cfx_Span.self) { stars in
      for star in stars {
        contour(g, star)
        g.drawPath(using: .fillStroke)
      }
    }
    g.restoreGState()
  }
}
