import CoreGraphics

/// A value snapshot of the independent Blood flock. Copies take their own
/// flight path when the next target arrives.
struct Flock {
  private var state = cfx_Flock()
  var config = coreDefaults.flock
  private var storage = [cfx_BirdPose]()
  private var count = 0
  var poses: ArraySlice<cfx_BirdPose> { storage.prefix(count) }
  var regions: [CGRect] { poses.map { $0.bounds.cg } }

  mutating func update(target: Point?, size: CGSize, time: Double, dt: Double) {
    var focus = cfx_Target(target)
    var display = cfx_Size(size)
    cfx_v1_flock_update(&state, &config, &focus, &display, time, dt)
    guard coreSucceeded() else {
      state = cfx_Flock()
      count = 0
      return
    }
    count = 0
    for _ in 0..<2 {
      let capacity = storage.count
      let n = cfx_v1_flock_sample(&state, &storage, capacity)
      guard coreSucceeded() else { return }
      if n <= capacity {
        count = Int(n)
        return
      }
      storage.ensureCapacity(n, fillingWith: cfx_BirdPose())
    }
  }

  func draw(_ g: CGContext) {
    for pose in poses {
      let bird = pose.bird
      g.saveGState()
      g.translateBy(x: bird.center.x, y: bird.center.y)
      g.rotate(by: bird.bank)
      g.scaleBy(x: bird.scale, y: pose.scale_y)
      g.rotate(by: -0.26)
      g.scaleBy(x: 1, y: -1)
      g.translateBy(x: -226, y: -188)
      drawBird(g, pose)
      g.restoreGState()
    }
  }
}

private let umber = color(0x904831)
private let parchment = color(0xf8e3b6)
private let turquoise = color(0x59b6d4)

private func drawBird(_ g: CGContext, _ pose: cfx_BirdPose) {
  g.setLineJoin(.round)
  g.setLineCap(.round)
  g.setStrokeColor(umber)
  g.setLineWidth(6)
  func p(_ x: Double, _ y: Double) -> Point { Point(x: x, y: y) }
  func fill(_ paint: CGColor = parchment) {
    g.closePath()
    g.setFillColor(paint)
    g.drawPath(using: .fillStroke)
  }
  func wing(_ w: cfx_Wing) {
    g.saveGState()
    defer { g.restoreGState() }
    g.concatenate(CGAffineTransform(
      a: pose.span, b: 0, c: pose.shear, d: 1, tx: pose.shift, ty: 0))
    g.move(to: w.shoulder.cg)
    g.addLine(to: w.wrist.cg)
    g.addQuadCurve(to: w.tip.cg, control: w.tip_control.cg)
    g.addCurve(to: w.base.cg, control1: w.trailing_a.cg, control2: w.trailing_b.cg)
    fill()
    g.setLineWidth(5)
    withElements(w.feathers, of: cfx_Quadratic.self) { feathers in
      for feather in feathers {
        feather.add(to: g)
        g.strokePath()
      }
    }
    g.move(to: w.shoulder.cg)
    g.addLine(to: w.wrist.cg)
    g.addQuadCurve(to: w.elbow.cg, control: w.elbow_control.cg)
    g.addQuadCurve(to: w.joint.cg, control: w.joint_control.cg)
    fill(turquoise)
  }
  wing(pose.far)
  if !pose.crossing { wing(pose.near) }
  // Tail and two trailing feet.
  g.move(to: p(264, 268))
  g.addCurve(to: p(275, 359), control1: p(278, 307), control2: p(279, 325))
  g.addCurve(to: p(341, 326), control1: p(282, 378), control2: p(329, 361))
  g.addQuadCurve(to: p(293, 267), control: p(303, 307))
  fill()
  for foot in [p(236, 260), p(255, 273)] {
    g.move(to: foot)
    g.addLine(to: foot + p(0, 39))
    g.addLine(to: foot + p(-29, 51))
    g.addLine(to: foot + p(-40, 45))
    g.move(to: foot + p(-29, 51))
    g.addLine(to: foot + p(-25, 57))
    g.strokePath()
  }
  g.move(to: p(184, 30))
  func curve(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) {
    g.addCurve(to: p(x, y), control1: p(a, b), control2: p(c, d))
  }
  curve(213, 68, 194, 43, 203, 61)
  curve(231, 121, 236, 73, 244, 99)
  curve(251, 158, 221, 149, 236, 153)
  curve(299, 278, 286, 163, 294, 220)
  curve(236, 268, 295, 318, 260, 273)
  curve(193, 125, 170, 233, 171, 169)
  curve(195, 70, 203, 106, 181, 103)
  g.addLine(to: p(184, 30))
  fill()
  g.move(to: p(206, 69))
  g.addLine(to: p(217, 69))
  g.saveGState()
  g.translateBy(x: pose.eye_offset, y: 0)
  g.move(to: p(217, 92))
  curve(223, 96, 206, 79, 229, 79)
  g.strokePath()
  g.restoreGState()
  if pose.crossing { wing(pose.near) }
}
