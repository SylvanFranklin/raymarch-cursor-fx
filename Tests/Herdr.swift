import AppKit

func checkPaneGeometry() throws {
  let decoder = JSONDecoder()
  func node(_ json: String) throws -> HerdrPane.Node {
    try decoder.decode(HerdrPane.Node.self, from: Data(json.utf8))
  }
  let layout = try node(#"""
    {"type":"row","id":"root","gap":8,"divider":{"width":2},"children":[
      {"type":"block","id":"sidebar","size":{"px":200}},
      {"type":"column","id":"main","children":[
        {"type":"block","id":"tabs","size":{"px":40}},
        {"type":"block","id":"terminals","content":{"tab":"active","pane":{"gap":4}}}
      ]},
      {"type":"block","id":"panel","size":{"px":150}}
    ]}
    """#)
  let saved = try decoder.decode(HerdrPane.LayoutState.self, from: Data(#"""
    {"nodes":{"sidebar":{"size":{"px":240}},"panel":{"hidden":true}}}
    """#.utf8)).nodes!
  let tab = try node(#"""
    {"type":"row","id":"split","children":[
      {"type":"block","id":"left","size":{"weight":1}},
      {"type":"column","id":"right","size":{"weight":2},"children":[
        {"type":"block","id":"top"},{"type":"block","id":"bottom"}
      ]}
    ]}
    """#)
  let window = CGRect(x: 20, y: 30, width: 1199, height: 800)
  func pane(_ id: String, zoom: Double = 1, zoomed: String? = nil, overlays: [String] = [],
            root: HerdrPane.Node = tab) -> CGRect? {
    let status = HerdrPane.Status(tab: "tab", focused_pane: id, layout: "main", zoom: zoom, overlays: overlays)
    return HerdrPane.rect(status: status, window: window, layout: layout, saved: saved, tab: root, zoomed: zoomed)
  }
  precondition(pane("left") == CGRect(x: 271, y: 71, width: 313, height: 758))
  precondition(pane("top") == CGRect(x: 590, y: 71, width: 628, height: 376))
  precondition(pane("bottom") == CGRect(x: 590, y: 453, width: 628, height: 376))
  precondition(pane("bottom", zoomed: "bottom") == CGRect(x: 271, y: 71, width: 947, height: 758))
  precondition(pane("bottom", zoom: 0.5, zoomed: "bottom") == CGRect(x: 146, y: 51, width: 1072, height: 778))
  precondition(pane("top", zoomed: "bottom") == nil && pane("missing") == nil)
  precondition(pane("bottom", overlays: ["picker"]) == nil && pane("bottom", zoom: 0) == nil)
  let stack = try node(#"""
    {"type":"stack","id":"stack","active":"second","padding":[10,6],"border":{"width":1},
     "header":{"height":28},"children":[{"type":"block","id":"first"},{"type":"block","id":"second"}]}
    """#)
  precondition(pane("first", root: stack) == nil)
  precondition(pane("second", root: stack) == CGRect(x: 278, y: 110, width: 933, height: 708))
  let framed = try node(#"""
    {"type":"block","id":"main","content":{"tab":"active","pane":{
      "lone":true,"border":{"width":1},"focus":{"width":3},"focus_lone":false,
      "header":{"height":32}}}}
    """#)
  let status = HerdrPane.Status(tab: "tab", focused_pane: "left", layout: "main", zoom: 1, overlays: [])
  let single = try node(#"{"type":"block","id":"left"}"#)
  let body = CGRect(x: 22, y: 64, width: 1195, height: 764)
  for root in [single, tab] {
    let zoomed = root.id == "left" ? nil : "left"
    precondition(HerdrPane.rect(status: status, window: window, layout: framed,
                               saved: [:], tab: root, zoomed: zoomed) == body)
  }
  let focused = HerdrPane.rect(status: status, window: window, layout: framed,
                               saved: [:], tab: tab, zoomed: nil)
  precondition(focused?.minX == 24 && focused?.minY == 66 && focused?.height == 760)
  let constrained = try node(#"""
    {"type":"row","id":"split","gap":1,"children":[{"type":"block","id":"a","min":400},
      {"type":"block","id":"b","max":150},{"type":"block","id":"c"}]}
    """#)
  let last = pane("c", root: constrained)!
  precondition(last.origin == Point(x: 823, y: 71) && last.height == 758)
  precondition(abs(last.width - (947.0 / 3 - 2)) < 0.001)
  let secondary = CGRect(x: -1250, y: -100, width: 1200, height: 790)
  precondition(HerdrPane.onScreen(secondary, primaryHeight: 900) ==
               CGRect(x: -1250, y: 210, width: 1200, height: 790))
}

func checkGlitchFrames() {
  let start = 10.0
  let box = CGRect(x: -80, y: 20, width: 160, height: 80)
  var hit = PaneGlitch(bounds: box, point: .init(x: -12, y: 70), start: start, power: 1)
  let tap = PaneGlitch(bounds: box, point: hit.point, start: start, power: 0)
  precondition(hit.frame(at: start - 0.001) == nil && hit.frame(at: start) == 0)
  precondition(tap.duration < hit.duration && hit.frame(at: start + hit.duration) == nil)
  precondition(hit.local(to: CGRect(x: 200, y: 0, width: 100, height: 100)) == nil)
  precondition(hit.local(to: CGRect(x: box.maxX, y: 0, width: 100, height: 100)) == nil)

  // Render the same crossing strike as one display and as two. All pixels, including
  // the transparent margin beyond the active pane, must be identical.
  func raster(_ screen: CGRect, _ time: Double) -> [UInt32] {
    let w = Int(screen.width), h = Int(screen.height)
    let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 4 * w,
                      space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    hit.local(to: screen)!.draw(g, at: time)
    return Array(UnsafeBufferPointer(start: g.data!.assumingMemoryBound(to: UInt32.self), count: w * h))
  }
  let both = CGRect(x: -100, y: 0, width: 200, height: 120)
  let original = raster(both, start)
  for source: HerdrFrame? in [nil, checkPanePixels()] {
    hit.contents = source
    let pixels = raster(both, start)
    let left = raster(CGRect(x: -100, y: 0, width: 100, height: 120), start)
    let right = raster(CGRect(x: 0, y: 0, width: 100, height: 120), start)
    precondition(pixels.contains { $0 != 0 } && pixels != raster(both, start + 0.04))
    precondition(raster(both, start + hit.duration).allSatisfy { $0 == 0 })
    if source != nil { precondition(pixels != original) }
    for (i, pixel) in pixels.enumerated() {
      let x = i % 200, y = i / 200
      precondition(pixel == (x < 100 ? left : right)[y * 100 + x % 100])
      if !(20..<180).contains(x) || !(20..<100).contains(y) { precondition(pixel == 0) }
    }
  }
}

private func checkPanePixels() -> HerdrFrame {
  // A 2x window with a magenta neighbor. Draw white strokes near the top
  // of the target, so a flipped crop or an extra column is detectable.
  let window = CGRect(x: -500, y: 60, width: 240, height: 180)
  let pane = CGRect(x: -470, y: 80, width: 160, height: 80)
  let g = CGContext(data: nil, width: 480, height: 360, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  g.setFillColor(color(0xff00ff))
  g.fill(CGRect(x: 0, y: 0, width: 480, height: 360))
  g.setFillColor(color(0x000000))
  g.fill(CGRect(x: 60, y: 160, width: 320, height: 160))
  g.setFillColor(color(0xffffff))
  g.fill(CGRect(x: 110, y: 210, width: 2, height: 100))
  g.fill(CGRect(x: 110, y: 310, width: 240, height: 2))
  let image = g.makeImage()!
  let frame = HerdrFrame(image, window: window, pane: pane, power: 1)!
  precondition(frame.clean.width == 320 && frame.clean.height == 160)
  func rgb(_ source: CGImage, _ x: Int, _ y: Int) -> UInt32 {
    let data = source.dataProvider!.data!
    let offset = y * source.bytesPerRow + x * 4
    return withExtendedLifetime(data) {
      let p = CFDataGetBytePtr(data)! + offset
      return UInt32(p[2]) << 16 | UInt32(p[1]) << 8 | UInt32(p[0])
    }
  }
  precondition(rgb(frame.clean, 0, 0) == 0 && rgb(frame.clean, 319, 159) == 0)
  precondition(rgb(frame.clean, 50, 20) == 0xffffff && rgb(frame.clean, 50, 140) == 0)
  precondition(rgb(frame.split, 42, 20) == 0x0000ff && rgb(frame.split, 58, 20) == 0xff0000)
  precondition(rgb(frame.split, 50, 20) == 0x00ff00)
  precondition(HerdrFrame(image, window: window, pane: pane.offsetBy(dx: -100, dy: 0), power: 0) == nil)
  precondition(HerdrFrame(image, window: window.insetBy(dx: -80, dy: 0), pane: pane, power: 1) == nil)
  return frame
}

@MainActor func checkWhipReleases() {
  let canvas = Canvas(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
  canvas.motion.size = canvas.frame.size
  canvas.style = .whip
  let point = Point(x: 300, y: 400)
  var strikes = [(Smack, Double)]()
  canvas.prepareCrack = { strikes.append(($0, $1)) }
  for button in [0, 1] {
    let down = 1 + Double(button), up = down + (button == 0 ? 0.05 : 1.1)
    canvas.mouseButton(button, down: true, point: point, time: down)
    canvas.advance(now: up, target: point)
    precondition(strikes.count == button)
    canvas.mouseButton(button, down: false, point: point, time: up)
    canvas.advance(now: up, target: point)
    canvas.advance(now: up + Smack.contact, target: point)
    precondition(strikes.count == button + 1)
    precondition(strikes[button].0.start == up && strikes[button].1 == Double(button))
  }
  canvas.advance(now: 3.5, target: nil)
  precondition(canvas.smack == nil)
  canvas.mouseButton(0, down: true, point: point, time: 4)
  canvas.mouseButton(0, down: false, point: nil, time: 4.1)
  canvas.advance(now: 4.1, target: nil)
  canvas.style = .tentacle
  canvas.mouseButton(0, down: true, point: point, time: 5)
  canvas.advance(now: 5, target: point)
  precondition(strikes.count == 2)
}

/// Drive the regular contact path without playing sound, sending mouse events,
/// or showing test pixels. With Herdr in the background, check suppression.
@MainActor func checkLiveHerdr() {
  NSApplication.shared.setActivationPolicy(.accessory)
  guard let herdr = NSRunningApplication.runningApplications(withBundleIdentifier: HerdrPane.bundleID).first,
        let target = HerdrPane.current(for: herdr.processIdentifier),
        let primary = NSScreen.screens.first else {
    print("Open a local pane in Herdr first.")
    exit(1)
  }
  let active = herdr.isActive
  let bounds = HerdrPane.onScreen(target.rect, primaryHeight: primary.frame.maxY)
  // A pane's center may sit between displays or outside a partially visible window.
  // After a Space change macOS can also report the entire window off screen.
  let display = NSScreen.screens.first { $0.frame.intersects(bounds) }
  let screen = display ?? primary
  let region = display?.frame.intersection(bounds) ?? primary.frame
  let center = Point(x: region.midX, y: region.midY)
  if display == nil {
    let burst = PaneGlitch(bounds: bounds, point: center, start: 0, power: 1)
    precondition(NSScreen.screens.allSatisfy { burst.local(to: $0.frame) == nil })
  }
  let app = App()
  app.style = .whip
  app.visible = true
  let distort = CommandLine.arguments.contains("--distort")
  UserDefaults.standard.register(defaults: [app.distortKey: distort])
  let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
  window.alphaValue = 0
  window.ignoresMouseEvents = true
  let canvas = Canvas(frame: CGRect(origin: .zero, size: screen.frame.size))
  canvas.style = .whip
  canvas.motion.size = canvas.frame.size
  canvas.prepareCrack = { [unowned app, unowned canvas] in app.prepareGlitch($0, power: $1, canvas: canvas) }
  window.contentView = canvas
  window.orderFrontRegardless()
  let link = window.displayLink(target: canvas, selector: #selector(Canvas.tick(_:)))
  app.overlays.append((window, link))
  defer { link.invalidate(); window.orderOut(nil) }
  let point = center - window.frame.origin
  enum Trial { case tap, cancelled, disabled, hidden }
  for trial in [Trial.tap, .cancelled, .disabled, .hidden] {
    UserDefaults.standard.register(defaults: [app.glitchKey: trial != .disabled])
    let time = CACurrentMediaTime()
    canvas.mouseButton(0, down: true, point: point, time: time - 0.05)
    canvas.mouseButton(0, down: false, point: point, time: time)
    canvas.advance(now: time, target: point)
    if trial == .cancelled { canvas.advance(now: time + 0.01, target: nil) }
    if trial == .hidden { app.visible = false }
    precondition(canvas.glitch == nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: Smack.contact + 0.07))
    if trial != .tap || !active || display == nil {
      precondition(canvas.glitch == nil)
    } else {
      let expected = bounds.offsetBy(dx: -window.frame.minX, dy: -window.frame.minY)
      precondition(canvas.glitch?.bounds == expected && canvas.glitch?.start == time + Smack.contact)
      precondition((canvas.glitch?.contents != nil) == distort)
      if distort { print("Herdr frame arrived for contact.") }
      canvas.advance(now: time + 0.5, target: point)
      precondition(canvas.glitch == nil)
    }
  }
  if display == nil { print("Off-screen Herdr pane lookup, clipping and suppression passed.") }
  else if !active { print("Background Herdr pane lookup and suppression passed.") }
  else { print("Herdr pane, contact, cleanup, cancellation, hiding and opt-out passed.") }
}
