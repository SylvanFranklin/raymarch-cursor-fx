import AppKit

final class SceneRandom: RandomNumberGenerator {
  func value(_ range: ClosedRange<CGFloat>) -> CGFloat {
    var source = self
    return .random(in: range, using: &source)
  }
  var seed: UInt64 = 123
  func next() -> UInt64 {
    seed = seed &* 6364136223846793005 &+ 1
    return seed
  }
}

// Exercise the display-link path at fixed timestamps, without creating a
// window, opening an app, reading the real pointer or playing a recording.
@MainActor func checkScenes(in directory: URL) throws {
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  func sheet(_ name: String, _ width: Int, _ height: Int, paint: (CGContext) -> Void) throws {
    let g = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false)
    paint(g)
    NSGraphicsContext.restoreGraphicsState()
    let pixels = UnsafeRawBufferPointer(start: g.data, count: g.height * g.bytesPerRow)
    precondition(pixels.contains { $0 != 0 })
    let png = NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])!
    try png.write(to: directory.appendingPathComponent(name + ".png"))
  }

  let screen = CGRect(x: 0, y: 0, width: 840, height: 520)
  let samples = [
    15, 80, 125, 159, 180, 218, 225, 231, 236, 245, 261, 330, 360,
    395, 560, 720, 995, 1100, 1110, 1140, 1160, 1190, 1230, 1380, 1420,
  ]
  for style in renderStyles {
    let canvas = Canvas(frame: screen)
    canvas.motion.size = screen.size
    canvas.motion.bottomOnly = style == .candyCane
    canvas.style = style
    #if !REFERENCE
    canvas.tracers.random = SceneRandom().value
    var initial = [Point]()
    #endif
    try sheet(style.rawValue, 2100, 1300) { g in
      var strikes = 0
      canvas.prepareCrack = { _, power in
        precondition(power == 1)
        strikes += 1
      }
      for frame in 0...samples.last! {
        let t = Double(frame) / 60
        let moving = Point(x: 425 + 264 * sin(t * 1.5), y: 250 + 201 * cos(t * 2.1))
        let target = frame < 340 || frame >= 1400 ? moving : Point(x: 110, y: 315)
        if frame == 150 && style == .whip {
          canvas.mouseButton(0, down: true, point: target, time: t)
        }
        if frame == 220 && style != .flock {
          canvas.mouseButton(0, down: style != .whip, point: target, time: t)
        }
        canvas.advance(now: t, target: (545...560).contains(frame) ? nil : target)
        #if !REFERENCE
        if style == .tracers {
          if frame == 15 {
            initial = canvas.tracers.targets
            precondition(initial.count == 5 && initial.allSatisfy(screen.contains))
          }
          if frame == 180 { precondition(canvas.tracers.targets == initial && canvas.tracers.cursor == target) }
          if frame == 225 { precondition(canvas.tracers.targets != initial) }
          if frame == 560 || frame == 1380 { precondition(canvas.tracers.opacity == 0) }
          if frame == 1420 { precondition(canvas.tracers.opacity > 0) }
        }
        #endif
        if frame == 231 && style != .flock { precondition(canvas.smack?.start == 220.0 / 60) }
        if frame == 330 { precondition(canvas.smack == nil) }
        if frame == 1380 { precondition(canvas.motion.extensionAmount == 0) }
        if frame == 1420 { precondition(canvas.motion.extensionAmount > 0) }
        guard let i = samples.firstIndex(of: frame) else { continue }
        g.saveGState()
        g.translateBy(x: Double(i % 5) * 420, y: Double(4 - i / 5) * 260)
        g.scaleBy(x: 0.5, y: 0.5)
        g.clip(to: screen)
        canvas.draw(screen)
        g.restoreGState()
      }
      precondition(strikes == (style == .whip ? 1 : 0))
    }
  }

  // Both sheets use the same generated 2x pane as the crop and RGB tests.
  let synthetic = checkPanePixels()
  for distort in [false, true] {
    try sheet(distort ? "split" : "scanlines", 900, 400) { g in
      for i in 0..<20 {
        g.saveGState()
        g.translateBy(x: CGFloat(i % 5) * 180, y: CGFloat(i / 5) * 100)
        let hit = PaneGlitch(bounds: CGRect(x: 10, y: 10, width: 160, height: 80),
                             point: Point(x: 45, y: 62), start: 10, power: i < 10 ? 1 : 0,
                             contents: distort ? synthetic : nil)
        hit.draw(g, at: 10 + Double(i % 10) * 0.028)
        g.restoreGState()
      }
    }
  }
}
