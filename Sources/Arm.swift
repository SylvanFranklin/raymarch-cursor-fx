import AppKit

private let reds = [
  0x42161c, 0x661f25, 0x842b2c, 0x99332e, 0xa83e35,
  0xd38a72, 0x944539, 0xe8ccba, 0xfff8eb, 0xbf705f,
].map(color)

private let coralColors = [
  0x180d11, 0x691321, 0xa41c20, 0xd42e22, 0xf64b30, 0xbd8126, 0xf6ce65, 0xffeaad, 0x100e16,
  0x812c4a,
].map(color)

extension Drawing {
  func drawArm(_ g: CGContext) {
    let snake = layout.arm.snake
    let palette = snake ? coralColors : reds
    func oval(_ color: Int, _ p: Point, _ a: Double, _ b: Double) {
      g.setFillColor(palette[color])
      g.fillEllipse(in: CGRect(x: p.x - a, y: p.y - b, width: 2 * a, height: 2 * b))
    }
    let tip = frame.tip
    guard let outline = surfaces.first?.vertices else { return }
    g.setLineCap(.round)
    g.setLineJoin(.round)
    g.beginPath()
    contour(g, outline, ribbon: true, close: false)
    g.setStrokeColor(palette[0])
    g.setLineWidth(snake ? 2 : 3.6)
    g.strokePath()
    oval(0, tip.center.cg, 4.25, 4.25)
    for band in surfaces.prefix(while: { $0.feature == cfx_Feature_Skin }) {
      g.beginPath()
      contour(g, band.vertices, ribbon: true)
      g.setFillColor(palette[Int(band.shade)])
      g.fillPath()
    }
    if snake {
      drawSnake(g, outline: outline)
      return
    }
    oval(3, tip.center.cg, 2.5, 2.5)
    for cup in cups.prefix(Int(frame.counts.cups)) {
      let a = cup.a, b = cup.b
      g.saveGState()
      g.translateBy(x: cup.center.x, y: cup.center.y)
      g.rotate(by: cup.angle)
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

  private func drawSnake(_ g: CGContext, outline: cfx_Span) {
    let palette = coralColors
    let head = frame.tip
    g.saveGState()
    g.beginPath()
    contour(g, outline, ribbon: true)
    g.clip()
    for ring in surfaces where ring.feature == cfx_Feature_Ring {
      g.beginPath()
      contour(g, ring.vertices)
      g.setFillColor(palette[Int(ring.shade)])
      g.fillPath()
    }
    let scales = CGMutablePath()
    for i in stride(from: Int(head.scales.first), to: head.scales.range.upperBound, by: 3) {
      scales.move(to: points[i].cg)
      scales.addLine(to: points[i + 1].cg)
      scales.addLine(to: points[i + 2].cg)
    }
    g.addPath(scales)
    g.setStrokeColor(palette[8])
    g.setAlpha(0.18)
    g.setLineWidth(0.65)
    g.strokePath()
    g.restoreGState()

    g.saveGState()
    defer { g.restoreGState() }
    g.translateBy(x: head.center.x, y: head.center.y)
    g.rotate(by: head.angle)
    if head.tongue.count > 0 {
      let i = Int(head.tongue.first)
      g.setStrokeColor(palette[9])
      g.setLineWidth(1.4)
      g.beginPath()
      g.move(to: points[i].cg)
      g.addLine(to: points[i + 1].cg)
      for end in [points[i + 2], points[i + 3]] {
        g.move(to: points[i + 1].cg)
        g.addLine(to: end.cg)
      }
      g.strokePath()
    }
    drawHead(g)
  }
}

private func drawHead(_ g: CGContext) {
  let palette = coralColors
  func ellipse(_ index: Int, _ x: Double, _ y: Double, _ a: Double, _ b: Double) {
    g.setFillColor(palette[index])
    g.fillEllipse(in: CGRect(x: x - a, y: y - b, width: a * 2, height: b * 2))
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
