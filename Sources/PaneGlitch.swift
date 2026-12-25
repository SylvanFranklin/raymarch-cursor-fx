import AppKit

/// A short burst of displaced scanlines and split color channels. This is drawn
/// over the pane without copying its pixels. All displays sample the same pattern.
struct PaneGlitch {
  let bounds: CGRect
  let point: Point
  let start: Double
  let power: Double
  var duration: Double { 0.18 + 0.08 * power }

  func frame(at time: Double) -> Int? {
    guard time >= start, time < start + duration else { return nil }
    return Int((time - start) * 36)
  }

  func local(to screen: CGRect) -> Self? {
    guard bounds.intersects(screen) else { return nil }
    return Self(bounds: bounds.offsetBy(dx: -screen.minX, dy: -screen.minY),
                point: point - screen.origin, start: start, power: power)
  }

  private static let cyan = color(0x37fcff), pink = color(0xff286b), gold = color(0xffca53)
  private static let dark = color(0x050514), light = color(0xe9fffb)

  func draw(_ g: CGContext, at time: Double) {
    guard let frame = frame(at: time), !bounds.isEmpty else { return }
    let progress = Double(frame) / (duration * 36)
    let intensity = (0.72 + 0.28 * power) * (1 - smooth(progress))
    let w = bounds.width, h = bounds.height
    let center = bounds.contains(point) ? point - bounds.origin : Point(x: w / 2, y: h / 2)
    let scale = min(1.3, max(0.5, min(w, h) / 640))
    let spread = (4 + 6 * power) * intensity * scale
    // Seed per impact and frame, never per draw call. Dirty rectangles can be repainted separately.
    var seed = start.bitPattern &+ UInt64(frame) &* 0x9e3779b97f4a7c15
    func noise() -> Double {
      seed = seed &* 6364136223846793005 &+ 1442695040888963407
      return Double(seed >> 32) / 4294967296
    }
    g.saveGState()
    defer { g.restoreGState() }
    g.clip(to: bounds)
    g.translateBy(x: bounds.minX, y: bounds.minY)
    g.setShouldAntialias(false)
    func strip(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ ink: CGColor, _ alpha: Double) {
      g.setAlpha(alpha * intensity)
      g.setFillColor(ink)
      g.fill(CGRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: max(1, height.rounded())))
    }

    // A broken raster, then a few wide displaced rows with fine, offset fragments.
    for y in stride(from: Double(frame % 3), to: h, by: 4.0) {
      strip(0, y, w, 1, Self.cyan, 0.085)
    }
    let clusters = Int(5 + 5 * intensity + power * 3)
    for i in 0..<clusters {
      let y = i == 0 ? center.y : noise() * h
      let depth = (i == 0 ? 35 : 6 + noise() * 21) * scale
      let direction = (noise() > 0.5 ? 1.0 : -1.0) * spread
      let lead = direction > 0 ? Self.cyan : Self.pink
      let tail = direction > 0 ? Self.pink : Self.cyan
      let left = i == 0 ? center.x - w * 0.44 : (noise() * 0.82 - 0.06) * w
      let width = i == 0 ? w * 0.93 : w * (0.18 + 0.59 * noise())
      strip(left, y - depth / 2, width, depth, Self.dark, 0.74)
      strip(left - direction, y + depth / 2, width, 2, lead, 0.65)
      strip(left + direction, y - depth / 2, width * 0.7, 1, tail, 0.8)
      for _ in 0..<Int(8 + 14 * intensity) {
        let x = left + width * noise()
        let row = y + (noise() - 0.5) * depth * 1.7
        let length = max(4, width * 0.19 * pow(noise(), 3))
        let thickness = scale * (1 + 4 * noise())
        strip(x + direction, row, length, thickness, lead, 0.88)
        strip(x - direction, row + 1, length, thickness, tail, 0.78)
        if noise() > 0.36 {
          strip(x, row, length, thickness, i == 0 ? Self.gold : Self.light, 0.84)
        }
      }
    }
  }
}
