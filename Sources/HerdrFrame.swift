import AppKit
import ImageIO

/// Two copies of just the pane, one with the red and blue channels out of register.
/// Prepare them once per strike so display links only draw moving strips.
struct HerdrFrame {
  let clean, split: CGImage

  // The app writes the PNG atomically. Read it in a directory only this user can
  // access and remove the directory before decoding, including on errors/timeouts.
  static func export(from socket: String) -> Data? {
    struct Reply: Decodable { let path: String }
    let files = FileManager.default
    let dir = files.temporaryDirectory.appendingPathComponent("Raymarch-Whip-" + UUID().uuidString)
    do {
      try files.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
      defer { try? files.removeItem(at: dir) }
      let file = dir.appendingPathComponent("frame.png")
      guard let reply: Reply = HerdrPane.request(["shot": file.path], at: socket, timeout: 450_000),
            reply.path == file.path else { return nil }
      return try Data(contentsOf: file, options: .uncached)
    } catch { return nil }
  }

  static func capture(_ target: HerdrPane.Target, power: Double) -> Self? {
    guard let data = export(from: target.socket),
          let source = CGImageSourceCreateWithData(data as CFData, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
    return Self(image, window: target.window, pane: target.rect, power: power)
  }

  init?(_ image: CGImage, window: CGRect, pane: CGRect, power: Double) {
    guard window.contains(pane), !window.isEmpty, !pane.isEmpty else { return nil }
    let sx = Double(image.width) / window.width, sy = Double(image.height) / window.height
    // The window may have been resized between the layout query and GPU readback.
    guard abs(sx - sy) < 0.01, (0.5...4).contains(sx) else { return nil }
    // Both the window bounds and the encoded image count rows from the top.
    let x = ceil((pane.minX - window.minX) * sx), y = ceil((pane.minY - window.minY) * sy)
    let width = floor((pane.maxX - window.minX) * sx) - x
    let height = floor((pane.maxY - window.minY) * sy) - y
    guard width >= 4, height >= 4,
          let crop = image.cropping(to: CGRect(x: x, y: y, width: width, height: height)) else { return nil }
    // Cropping alone would keep the entire window alive. Make independent,
    // bounded buffers, even for a pane that fills a large Retina display.
    let scale = min(1, sqrt(3_600_000 / (width * height)))
    let w = Int(width * scale), h = Int(height * scale)
    guard w >= 4, h >= 4, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    func buffer() -> CGContext? {
      CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: space, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue |
                  CGImageAlphaInfo.noneSkipFirst.rawValue)
    }
    guard let a = buffer(), let b = buffer() else { return nil }
    a.interpolationQuality = .low
    a.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
    guard let src = a.data?.assumingMemoryBound(to: UInt32.self),
          let dst = b.data?.assumingMemoryBound(to: UInt32.self) else { return nil }
    let shift = max(1, min(w / 4, Int(((1.6 + 2.6 * power) * sx * scale).rounded())))
    // xRGB words. Clamp samples at each row end so fragments can't spill into the next row.
    for row in 0..<h {
      let input = src + row * w, output = dst + row * w
      for column in 0..<w {
        output[column] = (input[max(0, column - shift)] & 0x00ff0000)
          | (input[column] & 0xff00ff00) | (input[min(w - 1, column + shift)] & 0x000000ff)
      }
    }
    guard let plain = a.makeImage(), let separated = b.makeImage() else { return nil }
    clean = plain
    split = separated
  }
}
