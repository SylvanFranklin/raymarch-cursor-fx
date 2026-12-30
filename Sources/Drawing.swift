import AppKit

/// Reused by one canvas. A larger display or a longer reach may require
/// growing a buffer. Only pure geometry is retried, never input or playback.
final class Drawing {
  private(set) var layout = cfx_Layout()
  private(set) var frame = cfx_Frame()
  private(set) var sections = [cfx_Section]()
  private(set) var points = [cfx_Point]()
  private(set) var cups = [cfx_Cup]()
  private(set) var patches = [cfx_Patch]()

  func sample(_ pose: cfx_Pose) {
    var pose = pose
    var plan = cfx_Layout()
    cfx_v1_layout(&pose, &plan)
    guard coreSucceeded() else { frame = cfx_Frame(); return }
    sample(plan)
  }

  func sample(_ plan: cfx_Layout) {
    layout = plan
    for _ in 0..<2 {
      let sizes = (sections.count, points.count, cups.count, patches.count)
      let complete = cfx_v1_sample(
        &layout, &frame, &sections, sizes.0, &points, sizes.1, &cups, sizes.2, &patches, sizes.3)
      guard coreSucceeded() else { break }
      if complete { return }
      let n = frame.counts
      sections.ensureCapacity(n.sections, fillingWith: cfx_Section())
      points.ensureCapacity(n.points, fillingWith: cfx_Point())
      cups.ensureCapacity(n.cups, fillingWith: cfx_Cup())
      patches.ensureCapacity(n.patches, fillingWith: cfx_Patch())
    }
    assertionFailure("Failed to sample a Cursor FX frame")
    frame = cfx_Frame()
  }

  var regions: [CGRect] {
    withElements(frame.regions, of: cfx_Rect.self) { $0.prefix(Int(frame.region_count)).map(\.cg) }
  }
  var surfaces: ArraySlice<cfx_Patch> { patches.prefix(Int(frame.counts.patches)) }

  func contour(_ g: CGContext, _ span: cfx_Span, ribbon: Bool = false, close: Bool = true) {
    let vertices = points[span.range]
    guard let first = vertices.first else { return }
    g.move(to: first.cg)
    // The source ribbons start with a line at the move point. The round
    // stroke at that join affects coverage when the first segment is tiny.
    for p in vertices.dropFirst(ribbon ? 0 : 1) { g.addLine(to: p.cg) }
    if close { g.closePath() }
  }

  func draw(_ g: CGContext, style: Style) {
    guard frame.region_count > 0 else { return }
    switch style {
    case .tentacle, .coral:
      g.saveGState()
      g.translateBy(x: layout.target.x, y: layout.target.y)
      g.rotate(by: layout.angle)
      drawArm(g)
      g.restoreGState()
      frame.impact.draw(g, ink: color(0x68221d))
    case .octopus: drawOctopus(g)
    case .whip: drawWhip(g)
    case .candyCane: drawCane(g)
    case .flock, .tracers: break
    }
  }
}

extension cfx_Impact {
  func draw(_ g: CGContext, ink: CGColor) {
    guard width > 0 else { return }
    g.saveGState()
    g.translateBy(x: point.x, y: point.y)
    g.scaleBy(x: scale, y: scale)
    g.setStrokeColor(ink)
    g.setLineCap(.round)
    g.setLineWidth(width)
    withElements(rays, of: cfx_Line.self) { for ray in $0 { ray.add(to: g) } }
    g.strokePath()
    g.restoreGState()
  }
}
