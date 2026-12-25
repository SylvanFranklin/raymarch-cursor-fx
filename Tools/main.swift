import AppKit

// Draw the icon using the same arm as the live overlay.
let folder = URL(fileURLWithPath: ".build/AppIcon.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
  for scale in 1...2 {
    let side = points * scale
    let g = CGContext(
      data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    g.scaleBy(x: Double(side) / 1024, y: Double(side) / 1024)
    let frame = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: frame, cornerWidth: 192, cornerHeight: 192, transform: nil)
    g.addPath(shape)
    g.clip()
    let colors = [color(0x142437), color(0x326b71)] as CFArray
    let tint = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil)!
    g.drawLinearGradient(tint, start: Point(x: 512, y: 100), end: Point(x: 512, y: 924), options: [])
    g.translateBy(x: 0, y: 110)
    g.saveGState()
    g.translateBy(x: 795, y: 645)
    g.rotate(by: 0.51)
    g.scaleBy(x: 2.8, y: 2.8)
    drawArm(g, reach: 320, time: 0.4, speed: 0, style: .tentacle)
    g.restoreGState()
    g.setLineJoin(.round)
    g.move(to: Point(x: 618, y: 565))
    for p in [(874, 400), (773, 375), (838, 247), (762, 208), (699, 341), (620, 270)] {
      g.addLine(to: Point(x: p.0, y: p.1))
    }
    g.closePath()
    g.setFillColor(color(0xfffbf1))
    g.setStrokeColor(color(0x142437))
    g.setLineWidth(25)
    g.drawPath(using: .fillStroke)
    let suffix = scale == 2 ? "@2x" : ""
    let file = folder.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
    try NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])!.write(to: file)
  }
}
