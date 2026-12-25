import AppKit

/// A short burst of displaced scanlines and split color channels. All displays
/// sample the same pattern, including when a pane straddles the display boundary.
struct PaneGlitch {
  let bounds: CGRect
  let point: Point
  let start: Double
  let power: Double
  var contents: HerdrFrame?
  var duration: Double { (contents == nil ? 0.18 : 0.25) + 0.08 * power }

  func frame(at time: Double) -> Int? {
    guard time >= start, time < start + duration else { return nil }
    return Int((time - start) * 36)
  }

  func local(to screen: CGRect) -> Self? {
    guard bounds.intersects(screen) else { return nil }
    return Self(bounds: bounds.offsetBy(dx: -screen.minX, dy: -screen.minY),
                point: point - screen.origin, start: start, power: power, contents: contents)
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
    if let contents {
      tear(contents, in: g, center: center, progress: progress, scale: scale, noise: noise)
    }
    // Keep the actual text and box drawing visible through the static.
    let staticStrength = contents == nil ? 1.0 : 0.32
    func strip(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ ink: CGColor, _ alpha: Double) {
      g.setAlpha(alpha * intensity * staticStrength)
      g.setFillColor(ink)
      g.fill(CGRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: max(1, height.rounded())))
    }

    // A broken raster, then a few wide displaced rows with fine, offset fragments.
    for y in stride(from: Double(frame % 3), to: h, by: 4.0) {
      strip(0, y, w, 1, Self.cyan, 0.085)
    }
    let clusters = Int((5 + 5 * intensity + power * 3) * (contents == nil ? 1 : 0.65))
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

  private func tear(_ source: HerdrFrame, in g: CGContext, center: Point, progress: Double,
                    scale: Double, noise: () -> Double) {
    let w = bounds.width, h = bounds.height
    let area = CGRect(origin: .zero, size: bounds.size)
    let decay = 1 - smooth(progress)
    let kick = min(w * 0.13, (24 + 31 * power) * scale) * decay
    g.interpolationQuality = .none
    // Let each band drop out as it settles. This reveals the live terminal
    // between the tears without blending a translucent copy over the full pane.
    let recovery = smooth((progress - 0.22) / 0.74)
    // Break the pane into rows of different heights. Offset whole words and box
    // edges, then split a few glyphs along the baseline with thin reversed tears.
    // Clip each strip separately. Large compound clip paths slow down Retina draws.
    func band(_ y: Double, _ height: Double, _ shift: Int) {
      let dx = (Double(shift) * kick / 6).rounded()
      guard dx != 0 else { return }
      let shifted = area.offsetBy(dx: dx, dy: 0)
      let image = abs(shift) >= 2 && progress < 0.70 ? source.split : source.clean
      g.saveGState()
      g.clip(to: CGRect(x: 0, y: y, width: w, height: height))
      g.draw(image, in: shifted)
      // Wrap the edge using pixels from this pane only.
      g.draw(image, in: shifted.offsetBy(dx: dx > 0 ? -w : w, dy: 0))
      g.restoreGState()
    }
    var y = 0.0
    let wave = progress * h * 0.9
    while y < h {
      let height = min(h - y, max(2, ((9 + 25 * noise()) * scale).rounded()))
      let distance = abs(y + height * 0.5 - center.y)
      let shock = max(0, 1 - abs(distance - wave) / (85 * scale))
      let strength = min(6, 1 + Int(4 * pow(noise(), 2) + 4 * shock))
      let direction = noise() < 0.5 ? 1 : -1
      let slice = noise() < 0.48 ? min(height / 2, ceil((1 + 4 * noise()) * scale)) : 0
      if noise() >= recovery {
        band(y, height - slice, direction * strength)
        if slice > 0 { band(y + height - slice, slice, -direction * min(6, strength + 2)) }
      }
      y += height
    }
  }
}
