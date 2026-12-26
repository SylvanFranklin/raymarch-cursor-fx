import AppKit

private let grip = [0x030406, 0x0e0f13, 0x191a20, 0x2a2c32, 0x565963].map(color)
private let lash = [0x190e0c, 0x522718, 0x874124, 0xaf6137, 0xe2a56b].map(color)
private let gripWeave = [0x373a40, 0x777c86].map(color)
private let lashWeave = [0x9f5a36, 0xf1b676].map(color)
private let lashShadow = color(0x38190e)

extension Drawing {
  func drawWhip(_ g: CGContext) {
    let whip = frame.whip
    g.saveGState()
    defer { g.restoreGState() }
    g.setLineCap(.round)
    g.setStrokeColor(color(0x07080b))
    g.setLineWidth(23 * whip.scale)
    whip.pommel.add(to: g)
    g.strokePath()

    func stitch(_ i: Int, _ ink: CGColor, _ width: Double, curved: Bool) {
      g.setStrokeColor(ink)
      g.setLineWidth(width)
      g.move(to: points[i].cg)
      if curved {
        g.addQuadCurve(to: points[i + 2].cg, control: points[i + 1].cg)
      } else {
        g.addLine(to: points[i + 1].cg)
      }
      g.strokePath()
    }

    for patch in surfaces {
      let i = Int(patch.vertices.first), shade = Int(patch.shade)
      switch Int(patch.feature) {
      case cfx_Feature_Grip, cfx_Feature_Lash:
        let palette = patch.feature == cfx_Feature_Grip ? grip : lash
        g.setFillColor(palette[shade])
        g.beginPath()
        contour(g, patch.vertices, ribbon: true, close: false)
        g.fillPath()
      case cfx_Feature_Binding, cfx_Feature_Trim:
        let binding = patch.feature == cfx_Feature_Binding
        stitch(i, color(binding ? 0x0b090a : 0x926034), 2.5, curved: false)
        stitch(i + 2, color(binding ? 0x5b5350 : 0xffdf92), 1, curved: false)
      case cfx_Feature_GripWeave, cfx_Feature_LashWeave:
        let handle = patch.feature == cfx_Feature_GripWeave
        stitch(i, handle ? grip[0] : lashShadow, 1.25, curved: true)
        stitch(i + 3, (handle ? gripWeave : lashWeave)[shade], 0.65, curved: true)
      default: assertionFailure("Unexpected leather patch")
      }
    }
    guard whip.extended else { return }
    g.setStrokeColor(color(0x422416))
    g.setLineWidth(1)
    withElements(whip.tassels, of: cfx_Quadratic.self) { tassels in
      for tassel in tassels {
        tassel.add(to: g)
        g.strokePath()
      }
    }
    g.setLineWidth(3.5)
    whip.knot.add(to: g)
    g.strokePath()
    if whip.highlight.count > 0 {
      g.saveGState()
      g.setAlpha(0.9 * whip.tension)
      g.setLineWidth(2.2 * whip.scale)
      g.setStrokeColor(color(0xffbc45))
      contour(g, whip.highlight, ribbon: true, close: false)
      g.strokePath()
      g.restoreGState()
    }
    frame.impact.draw(g, ink: color(0xea902c))
  }
}
