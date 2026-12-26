import AppKit

/// The core receives pane-local geometry only. Each display clips the same
/// pattern to its own portion of the pane. All image access stays here.
struct PaneGlitch {
  let bounds: CGRect
  let point: Point
  let start: Double
  let power: Double
  var contents: HerdrFrame?

  private var input: cfx_Glitch {
    cfx_Glitch(size: cfx_Size(bounds.size), point: cfx_Point(point - bounds.origin),
               start: start, power: power, contents: contents != nil)
  }

  private func timing(_ time: Double) -> (duration: Double, frame: Int?) {
    var request = input
    var duration = 0.0
    let frame = cfx_v1_glitch_frame(&request, time, &duration)
    guard coreSucceeded() else { return (0, nil) }
    return (duration, frame < 0 ? nil : Int(frame))
  }

  var duration: Double { timing(start).duration }
  func frame(at time: Double) -> Int? { timing(time).frame }

  func local(to screen: CGRect) -> Self? {
    guard bounds.intersects(screen) else { return nil }
    return Self(bounds: bounds.offsetBy(dx: -screen.minX, dy: -screen.minY),
                point: point - screen.origin, start: start, power: power, contents: contents)
  }

  private static let colors = [0x37fcff, 0xff286b, 0xffca53, 0x050514, 0xe9fffb].map(color)

  func draw(_ g: CGContext, at time: Double) {
    var request = input
    var strips = [cfx_Strip](repeating: cfx_Strip(), count: 1024)
    var count = cfx_v1_glitch_sample(&request, time, &strips, 1024)
    guard coreSucceeded(), count > 0 else { return }
    if count > strips.count {
      strips.ensureCapacity(count, fillingWith: cfx_Strip())
      let capacity = strips.count
      count = cfx_v1_glitch_sample(&request, time, &strips, capacity)
      guard coreSucceeded(), count <= capacity else { return }
    }

    g.saveGState()
    defer { g.restoreGState() }
    g.clip(to: bounds)
    g.translateBy(x: bounds.minX, y: bounds.minY)
    g.setShouldAntialias(false)
    if contents != nil { g.interpolationQuality = .none }
    for strip in strips.prefix(Int(count)) {
      if strip.ink == cfx_Ink_Clean || strip.ink == cfx_Ink_Split {
        guard let contents else { continue }
        let image = strip.ink == cfx_Ink_Split ? contents.split : contents.clean
        let shifted = CGRect(origin: Point(x: strip.shift, y: 0), size: bounds.size)
        g.saveGState()
        g.clip(to: strip.rect.cg)
        g.draw(image, in: shifted)
        // Wrap the edge using pixels from this pane only.
        g.draw(image, in: shifted.offsetBy(dx: strip.shift > 0 ? -bounds.width : bounds.width, dy: 0))
        g.restoreGState()
      } else {
        g.setAlpha(strip.alpha)
        g.setFillColor(Self.colors[Int(strip.ink)])
        g.fill(strip.rect.cg)
      }
    }
  }
}
