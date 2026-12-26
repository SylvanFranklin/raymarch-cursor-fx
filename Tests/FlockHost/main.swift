// A second host with no overlay, AppKit, display link, pointer or audio input.
// Drive a small continuously orbiting flock from an arbitrary focus instead.
import CoreGraphics

let size = CGSize(width: 420, height: 260)
let focus = CGPoint(x: size.width / 2, y: size.height / 2)
var flock = Flock()
flock.config.count = 4
flock.config.cycle = 0
flock.config.orbit_scale = 0.4
flock.config.bird_scale = 0.6
flock.config.delay = 0
flock.config.delay_step = 0

for i in 0...420 {
  flock.update(target: focus, size: size, time: Double(i) / 60, dt: 1 / 60)
}
precondition(flock.poses.count == 4)
for pose in flock.poses {
  precondition(!pose.bird.departing && pose.bird.scale < 0.12)
  precondition(abs(pose.bird.center.x - focus.x) < 80)
  precondition(abs(pose.bird.center.y - focus.y) < 80)
}
let g = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
flock.draw(g)
let pixels = UnsafeRawBufferPointer(start: g.data, count: g.height * g.bytesPerRow)
precondition(pixels.contains { $0 != 0 })

// A copied session has independent history and departure state.
let copy = flock
for i in 421...720 {
  flock.update(target: nil, size: size, time: Double(i) / 60, dt: 1 / 60)
}
precondition(flock.poses.isEmpty && copy.poses.count == 4)
