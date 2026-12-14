import AppKit

var m = Motion(size: CGSize(width: 1200, height: 900))
for (edge, target) in [
  (Edge.left, Point(x: 320, y: 400)), (.top, Point(x: 600, y: 850)),
  (.right, Point(x: 1100, y: 440)), (.bottom, Point(x: 700, y: 30)),
] {
  for _ in 0..<60 { m.step(target: target, dt: 1 / 60) }
  precondition(m.edge == edge && (m.center - target).length < 0.1)
}
for _ in 0..<20 { m.step(target: nil, dt: 1 / 60) }
precondition(m.area.isEmpty)
let g = CGContext(
  data: nil, width: 680, height: 660, bitsPerComponent: 8, bytesPerRow: 0,
  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
g.setFillColor(CGColor(gray: 0.9, alpha: 1))
g.fill(CGRect(x: 0, y: 0, width: 680, height: 660))
for (i, d) in [580.0, 380, 110, 25].enumerated() {
  g.saveGState()
  g.translateBy(x: d, y: 565 - Double(i) * 160)
  drawArm(g, reach: d, time: Double(i) * 2 + 0.4, speed: 0)
  g.setFillColor(CGColor(gray: 0, alpha: 1))
  g.fillEllipse(in: CGRect(x: -2, y: -2, width: 4, height: 4))
  g.restoreGState()
}
try NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])!.write(
  to: URL(fileURLWithPath: CommandLine.arguments[1]))
