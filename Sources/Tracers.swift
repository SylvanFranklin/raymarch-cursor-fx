import AppKit

struct Tracers {
  static let colors: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemTeal]
  private(set) var targets: [Point] = []
  private(set) var cursor = Point.zero
  private(set) var opacity = 0.0

  var random: (ClosedRange<CGFloat>) -> CGFloat = { .random(in: $0) }

  // Keep each numbered endpoint anchored until a click. Space the labels apart
  // and bound the retries even when the display is too small to fit them.
  mutating func update(cursor: Point?, area: CGRect, amount: Double, clicked: Bool) -> Bool {
    let alpha = min(1, amount * 2)
    guard clicked || alpha != opacity || (cursor != nil && cursor != self.cursor) else { return false }
    opacity = alpha
    if let cursor { self.cursor = cursor }
    if targets.isEmpty || clicked {
      let box = area.insetBy(dx: min(32, area.width / 2), dy: min(32, area.height / 2))
      targets.removeAll(keepingCapacity: true)
      for _ in Self.colors {
        var point = self.cursor
        for _ in 0..<20 {
          point = Point(x: random(box.minX...box.maxX), y: random(box.minY...box.maxY))
          if ([self.cursor] + targets).allSatisfy({ hypot(point.x - $0.x, point.y - $0.y) > 80 }) { break }
        }
        targets.append(point)
      }
    }
    return true
  }

  func draw(_ g: CGContext) {
    guard opacity > 0 else { return }
    g.saveGState()
    defer { g.restoreGState() }
    g.setAlpha(opacity)
    g.setLineCap(.round)
    g.setLineWidth(2)
    for (point, color) in zip(targets, Self.colors) {
      g.setStrokeColor(color.cgColor)
      g.move(to: cursor)
      g.addLine(to: point)
      g.strokePath()
    }
    g.setLineWidth(1.5)
    for (i, point) in targets.enumerated() {
      let color = Self.colors[i]
      let ring = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
      g.setFillColor(color.withAlphaComponent(0.18).cgColor)
      g.fillEllipse(in: ring)
      g.setStrokeColor(color.cgColor)
      g.strokeEllipse(in: ring)
      let label = CGRect(x: point.x + (point.x < cursor.x ? -26 : 8), y: point.y - 7, width: 18, height: 15)
      g.setFillColor(CGColor(gray: 0, alpha: 0.8))
      g.addPath(CGPath(roundedRect: label, cornerWidth: 3, cornerHeight: 3, transform: nil))
      g.fillPath()
      ("\(i + 1)" as NSString).draw(at: label.origin + Point(x: 6, y: 1), withAttributes: [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium), .foregroundColor: color
      ])
    }
    let cyan = NSColor.systemCyan
    g.setShadow(offset: .zero, blur: 4, color: cyan.withAlphaComponent(0.45).cgColor)
    g.setStrokeColor(cyan.withAlphaComponent(0.9).cgColor)
    g.strokeEllipse(in: CGRect(x: cursor.x - 11, y: cursor.y - 11, width: 22, height: 22))
  }
}
