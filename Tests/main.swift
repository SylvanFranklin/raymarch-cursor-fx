import AppKit

if let flag = CommandLine.arguments.last, flag == "--trace-reference" || flag == "--trace-compare" {
  checkTraces(reference: flag == "--trace-reference")
  exit(0)
}

// The original Swift engine only supports the first six effects.
let renderStyles = Style.allCases.filter {
  ProcessInfo.processInfo.environment["COMPARE_ORIGINAL"] == nil || $0.rawValue != "Tracers"
}

if CommandLine.arguments.contains("--scenes") {
  let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
  try MainActor.assumeIsolated { try checkScenes(in: output) }
  exit(0)
}

try checkPaneGeometry()
checkGlitchFrames()
MainActor.assumeIsolated { checkWhipReleases() }
if CommandLine.arguments.contains("--live-herdr") {
  MainActor.assumeIsolated { checkLiveHerdr() }
  exit(0)
}

for choice in Style.allCases.map(\.rawValue) + ["None"] {
  let slug = choice.replacingOccurrences(of: " ", with: "-")
  for scheme in ["raymarch-cursor-fx", "sylvan-tentacle"] {
    let pick = URL(string: "\(scheme)://effects/\(slug)")!
    precondition(EffectRequest.name(for: pick) == choice)
    precondition(EffectRequest.name(for: pick, current: choice) == choice)
  }
  let shortcut = URL(string: "raymarch-cursor-fx://effects/\(slug)?toggle=1")!
  precondition(EffectRequest.name(for: shortcut) == choice)
  for previous in Style.allCases.map(\.rawValue) + ["None"] {
    let expected = previous == choice ? "None" : choice
    precondition(EffectRequest.name(for: shortcut, current: previous) == expected)
  }
}
for bad in ["https://effects/Whip", "raymarch-cursor-fx://other/None",
            "raymarch-cursor-fx://effects/foo/Whip", "raymarch-cursor-fx://effects/Unknown"] {
  precondition(EffectRequest.name(for: URL(string: bad)!) == nil)
}

// The last S-bend stays visible even at full reach, with a smooth join at both ends.
for snake in [true, false] {
  for time in stride(from: 0.0, through: 6.0, by: 0.1) {
    let neck = Neck(length: 1600, time: time, snake: snake)
    precondition(neck.offset(neck.span * 0.25) < -20)
    precondition(neck.offset(neck.span * 0.75) > 20)
    precondition(abs(neck.offset(0.01)) < 0.001)
    precondition(abs(neck.offset(neck.span - 0.01)) < 0.001)
    precondition(neck.offset(neck.span + 1) == 0)
  }
}

var m = Motion(size: CGSize(width: 1200, height: 900))
for (edge, target) in [
  (Edge.left, Point(x: 320, y: 400)), (.top, Point(x: 600, y: 850)),
  (.right, Point(x: 1100, y: 440)), (.bottom, Point(x: 700, y: 30)),
] {
  for _ in 0..<120 { m.step(target: target, dt: 1 / 60) }
  precondition(m.edge == edge && (m.center - target).length < 0.1)
}
for _ in 0..<20 { m.step(target: nil, dt: 1 / 60) }
precondition(m.area.isEmpty)
// Trace each corner in both directions, including the perimeter wrap at zero.
for hz in [60.0, 120.0] {
  var idle = Motion(size: m.size)
  let pointer = Point(x: 400, y: 300)
  func advance(_ from: Double, _ to: Double, _ point: Point) {
    for n in Int(from * hz)..<Int(to * hz) {
      idle.update(target: point, now: Double(n) / hz, dt: 1 / hz)
    }
  }
  precondition(idle.hideWhenIdle && idle.area.isEmpty)
  advance(0, 0.5, pointer)
  precondition(idle.extensionAmount > 0 && idle.extensionAmount < 0.4)
  advance(0.5, 10, pointer)
  precondition(idle.extensionAmount == 1)
  advance(10, 10.5, pointer)
  precondition(idle.extensionAmount > 0 && idle.extensionAmount < 0.6)
  let moved = pointer + Point(x: 1, y: 0)
  advance(10.5, 20.5, moved)
  precondition(idle.extensionAmount == 1)
  advance(20.5, 24, moved)
  precondition(idle.area.isEmpty)
  advance(24, 24.5, pointer)
  precondition(idle.extensionAmount > 0 && idle.extensionAmount < 0.4)
  advance(24.5, 36, pointer)
  precondition(idle.area.isEmpty)
  idle.hideWhenIdle = false
  advance(36, 48, pointer)
  precondition(idle.extensionAmount == 1)
  // A stationary cursor beyond the corner used to make the arm snap
  // backwards as its base passed from the straight onto the arc.
  var crossing = Motion(size: m.size)
  var previousRate = 0.0
  for frame in 0..<Int(14 * hz) {
    let before = crossing.bend
    let target = Double(frame) < hz ? Point(x: 176, y: 25) : Point(x: 1175, y: 450)
    crossing.step(target: target, dt: 1 / hz)
    let rate = (crossing.bend - before) * hz
    if Double(frame) > 3 * hz {
      precondition(abs(rate - previousRate) * hz < 400)
    }
    previousRate = rate
  }
  var chase = Motion(size: m.size)
  let start = Point(x: 25, y: 450)
  let finish = Point(x: 1175, y: 450)
  for _ in 0..<Int(2 * hz) { chase.step(target: start, dt: 1 / hz) }
  let root = chase.anchor
  for frame in 1...Int(15 * hz) {
    chase.step(target: finish, dt: 1 / hz)
    if frame == Int(0.4 * hz) {
      precondition(chase.anchor == root && (chase.center - finish).length < 1)
    }
    if frame == Int(7 * hz) {
      precondition(abs(chase.bend) > 100 && abs(chase.anchor.x - 600) < 200)
    }
  }
  precondition((chase.anchor - Point(x: 1312, y: 450)).length < 1)
  for x in [0.0, 1200.0] {
    for y in [0.0, 900.0] {
      let corner = Point(x: x, y: y)
      var arm = Motion(size: m.size)
      var closest = Double.infinity
      for _ in 0..<Int(2 * hz) {
        arm.step(target: corner + Point(x: x == 0 ? 16 : -16, y: y == 0 ? 176 : -176), dt: 1 / hz)
      }
      for frame in 0...Int(hz * 12) {
        let phase = Double(frame) / hz
        let t = clamp(phase - 0.5) - clamp(phase - 6)
        let target =
          corner
          + Point(x: (x == 0 ? 1 : -1) * (16 + 160 * t), y: (y == 0 ? 1 : -1) * (176 - 160 * t))
        let old = arm.anchor
        arm.step(target: target, dt: 1 / hz)

        precondition(arm.extensionAmount == 1)
        precondition((arm.anchor - old).length < 210 / hz)
        let q = arm.anchor
        let projected = Point(x: min(1200, max(0, q.x)), y: min(900, max(0, q.y)))
        precondition(abs((q - projected).length - 112) < 0.001)
        closest = min(closest, (q - corner).length)
      }
      precondition(closest < 112.01)
    }
  }
}
// Trace a full turn in both directions, including the perimeter seam.
for size in [CGSize(width: 1260, height: 640), CGSize(width: 900, height: 1440)] {
  let path = Perimeter(size: size)
  for step in [-1.0, 1.0] {
    var previous = OctopusEntry(path, 0)
    var velocity = Point.zero
    for i in 1...Int(path.length.rounded(.up)) {
      let entry = OctopusEntry(path, Double(i) * step)
      let movement = entry.edge - previous.edge
      // Keep translating while turning, with no abrupt change in speed or heading.
      precondition(movement.length > 0.55 && movement.length < 1.01)
      precondition((entry.inward - previous.inward).length < 0.0032)
      if i > 1 { precondition((movement - velocity).length < 0.02) }
      let root = entry.edge - entry.inward * 24
      precondition(!CGRect(origin: .zero, size: size).contains(root))
      previous = entry
      velocity = movement
    }
  }
}

let octopus = CommandLine.arguments.contains("--octopus")
var scene = Motion(size: CGSize(width: 1260, height: 640))
for _ in 0..<120 { scene.step(target: Point(x: 630, y: 292), dt: 1 / 60) }
// Both followers strike the recorded click even if the pointer has moved.
let click = Smack(point: scene.tip + Point(x: 84, y: 39), start: 8)
for i in 0...1 {
  let time = click.start + Smack.contact + Double(i) * 0.055
  let hit = Octopus(scene, time: time, smack: click)
  let normal = Octopus(scene, time: time)
  precondition(hit.followers == 2)
  precondition((hit.arms[i].last! - click.point).length < 0.01)
  let windup = Octopus(scene, time: time - 0.10, smack: click)
  precondition((windup.arms[i].last! - scene.tip).length > 88)
  precondition(hit.arms.dropFirst(2) == normal.arms.dropFirst(2))
}
// In arm coordinates the click is the origin. Include the length of the snout.
for snake in [false, true] {
  for reach in [16.0, 55, 110, 160, 380, 900] {
    for frame in 0...68 {
      let time = click.start + Double(frame) / 100
      let phase = click.phase(at: time)
      let sections = armSections(
        reach: reach, time: time, speed: 0.5, bend: 32,
        snake: snake, phase: phase)
      precondition(sections.allSatisfy { $0.tangent.length.isFinite })
      if frame == 0 {
        precondition(sections.allSatisfy { $0.center.length > 45 })
      }
      if frame == 18 {
        let tip = sections.last!
        let contact = tip.center + tip.tangent * (snake ? 24 : 0)
        precondition(contact.length < 0.001)
      }
    }
  }
}
let settled = click.start + Smack.duration
precondition(Octopus(scene, time: settled, smack: click).arms == Octopus(scene, time: settled).arms)
var resting = scene
resting.update(target: scene.tip, now: 0, dt: 1 / 60)
for _ in 0..<70 { resting.update(target: scene.tip, now: 11, dt: 1 / 60) }
precondition(resting.extensionAmount == 0)
resting.update(target: scene.tip, now: 12, dt: 1 / 60, clicked: true)
precondition(resting.extensionAmount > 0)

var counts = Set<Int>()
var peeks = [Double]()
for frame in 0..<360 {
  let pose = Octopus(scene, time: Double(frame) / 6)
  peeks.append(pose.peek)
  counts.insert(pose.arms.count)
  // The whole resting curl stays clear, with the leading arm still nearby.
  for arm in pose.arms.prefix(pose.followers) {
    precondition(arm.allSatisfy { ($0 - scene.tip).length > 50 })
  }
  precondition((pose.arms[0].last! - scene.tip).length < 125)
  precondition((1...2).contains(pose.followers))
  precondition(pose.regions.count == pose.arms.count + 1)
  for region in pose.regions { precondition(!region.isInfinite && !region.isNull) }
}
precondition(counts == Set(1...8))
precondition(peeks.min()! < 90 && peeks.max()! > 150)
for target in [Point.zero, Point(x: 1260, y: 640), Point(x: 1259, y: 320), Point(x: 50, y: 639)] {
  var corner = Motion(size: scene.size)
  for _ in 0..<120 { corner.step(target: target, dt: 1 / 60) }
  let pose = Octopus(corner, time: 6)
  for arm in pose.arms {
    precondition(!CGRect(origin: .zero, size: scene.size).contains(arm[0]))
    precondition(arm.allSatisfy { $0.x.isFinite && $0.y.isFinite })
  }
}
func flockPose(at time: Double) -> Flock {
  var flock = Flock()
  for frame in 0...180 {
    flock.update(
      target: scene.tip, size: scene.size, time: time - 3 + Double(frame) / 60, dt: 1 / 60)
  }
  return flock
}

for hz in [30.0, 60, 120] {
  let dt = 1 / hz
  var flock = Flock()
  var departures = 0
  var curved = Set<Int>()
  var rolls = 0
  let screen = CGRect(origin: .zero, size: scene.size)
  for frame in 0...Int(24 * hz) {
    let t = Double(frame) * dt
    let previous = flock.birds
    flock.update(target: t < 18 ? scene.tip : nil, size: scene.size, time: t, dt: dt)
    for old in previous {
      if let bird = flock.birds.first(where: { $0.id == old.id }) {
        if let course = bird.exitDirection {
          let cross = course.x * bird.velocity.y - course.y * bird.velocity.x
          if abs(cross) > bird.velocity.length * 0.5 { curved.insert(bird.id) }
        }
        if old.rollProgress < 1 && bird.rollProgress == 1 { rolls += 1 }
        precondition(abs(bird.bank) <= 0.961)
        precondition(abs(bird.bank - old.bank) <= 2.81 * dt)
        precondition((bird.center - old.center).length < 625 * dt)
      } else {
        departures += 1
        // Even at the last sampled frame, any remaining overlap is at
        // most one step of flight.
        precondition(!screen.insetBy(dx: 625 * dt, dy: 625 * dt).intersects(old.bounds))
      }
    }
  }
  precondition(rolls >= 7)
  precondition(departures >= 7 && curved.count >= 5 && flock.birds.isEmpty)
  var chasing = flockPose(at: 5)
  var stationary = chasing
  let jump = scene.tip + Point(x: 400, y: 100)
  for frame in 1...Int(2 * hz) {
    let t = Double(frame) * dt
    chasing.update(target: jump, size: scene.size, time: 5 + t, dt: dt)
    stationary.update(target: scene.tip, size: scene.size, time: 5 + t, dt: dt)
    if t < 0.16 {
      precondition(chasing.birds.map(\.center) == stationary.birds.map(\.center))
    }
  }
  precondition(chasing.birds.filter { ($0.center - jump).length < 180 }.count >= 2)
}
let candy = CommandLine.arguments.contains("--candy")
let whip = CommandLine.arguments.contains("--whip")
// The cane can follow a pointer across the top corners without its base
// rounding either corner, even on re-entry or when waking from idle.
for size in [CGSize(width: 1440, height: 900), CGSize(width: 800, height: 1200)] {
  var caneMotion = Motion(size: size)
  caneMotion.bottomOnly = true
  let screen = CGRect(origin: .zero, size: size)
  for pointer in [Point(x: 1, y: size.height - 1), Point(x: size.width - 1, y: size.height - 1),
                  Point(x: size.width / 2, y: 0), .zero] {
    for _ in 0..<180 {
      caneMotion.step(target: pointer, dt: 1 / 60)
      precondition(caneMotion.edge == .bottom)
      precondition(caneMotion.anchor.y == -Perimeter(size: size).radius)
      precondition((0...size.width).contains(caneMotion.anchor.x))
    }
    let idle = CandyCane(caneMotion, time: 0, smack: nil)
    precondition(screen.contains(idle.tip))
    let tap = Smack(point: pointer, start: 0)
    let hit = CandyCane(caneMotion, time: Smack.contact, smack: tap)
    precondition((hit.tip - pointer).length < 0.001)
  }
  for _ in 0..<16 { caneMotion.step(target: nil, dt: 1 / 60) }
  precondition(caneMotion.extensionAmount == 0)
  caneMotion.step(target: Point(x: 54, y: size.height - 1), dt: 1 / 60)
  precondition(caneMotion.anchor.y < 0 && caneMotion.center.y < 0)
}

// A normal tap stays uncharged. Holding winds up smoothly and never fires on its own.
let hold = WhipHold(button: 0, start: 0)
precondition(hold.power(at: 0.075) == 0)
precondition(abs(hold.power(at: 0.55) - 0.5) < 0.001)
precondition(hold.power(at: 1) == 1 && hold.power(at: 30) == 1)

func checkGrip(_ pose: Whip, _ size: CGSize) {
  let band = CGRect(x: 0, y: 0, width: size.width, height: size.height / 3)
  let first = pose.sections[0]
  precondition(first.roll < 0)
  for s in pose.sections.prefix(while: { $0.roll <= 9 }) {
    precondition(band.insetBy(dx: s.radius + 1, dy: s.radius + 1).contains(s.center))
    if s.roll < -2 { precondition((s.tangent - first.tangent).length < 0.001) }
  }
}

for size in [CGSize(width: 1440, height: 900), CGSize(width: 900, height: 1440),
             CGSize(width: 2560, height: 1080), CGSize(width: 640, height: 360)] {
  let w = size.width, h = size.height
  let moved = Point(x: w * 0.34, y: h * 0.6)
  for p in [Point.zero, Point(x: w, y: h), Point(x: w, y: 0), Point(x: 0, y: h),
            Point(x: w * 0.1, y: h * 0.1), Point(x: w * 0.5, y: h * 0.5)] {
    let parked = Whip(size: size, target: p, time: 0, extensionAmount: 0)
    checkGrip(parked, size)
    precondition(abs(parked.sections.last!.roll) < 0.001)
    let hit = Smack(point: p, start: 1)
    for power in [0.0, 0.5, 1.0] {
      let waiting = Whip(size: size, target: p, time: 1, power: power)
      precondition(waiting.impact < 0)
      checkGrip(waiting, size)
      for age in [0.0, 0.08, 0.15, Smack.contact, 0.29, 0.45, Smack.duration] {
        let pose = Whip(size: size, target: age == 0 ? p : moved, time: hit.start + age,
                        smack: hit, power: power)
        checkGrip(pose, size)
        precondition(pose.sections.allSatisfy {
          pose.bounds.contains($0.center) && $0.radius > 0 && $0.tangent.length.isFinite
        })
        if age == 0 { precondition(pose.sections.map(\.center) == waiting.sections.map(\.center)) }
        if age == Smack.contact {
          precondition((pose.sections.last!.center - p).length < 0.001)
          if p == pose.sections[0].center {
            // A strike on the pommel should loop around the grip.
            precondition(pose.sections.contains { $0.center.y > p.y + 0.035 * h })
          }
        }
        if power == 1 && age == 0.29 {
          let extent = pose.sections.last!.center - pose.sections.first!.center
          let fraction = w >= h ? extent.x / w : extent.y / h
          precondition(abs(fraction - 0.80) < 0.001)
        }
      }
    }
  }
}

// A tap still swings up, passes through the release and rebounds below it.
let strike = Smack(point: Point(x: 720, y: 300), start: 0)
func swing(at time: Double) -> Whip {
  Whip(size: scene.size, target: strike.point, time: time, smack: strike)
}
precondition(swing(at: 0.105).sections.last!.center.y > strike.point.y + 100)
precondition(swing(at: 0.33).sections.last!.center.y < strike.point.y - 100)
for frame in 0...68 {
  let cane = CandyCane(root: scene.anchor, target: scene.center, time: click.start + Double(frame)/100, smack: click)
  precondition(cane.bounds.contains(cane.tip) && cane.angle.isFinite)
  if frame == 18 { precondition((cane.tip - click.point).length < 0.001) }
  let pose = Whip(scene, time: click.start + Double(frame) / 100, smack: click)
  precondition(pose.sections.allSatisfy { pose.bounds.contains($0.center) && $0.radius > 0 })
  if frame == 18 { precondition((pose.sections.last!.center - click.point).length < 0.001) }
  if frame == 0 { precondition((pose.sections.last!.center - scene.tip).length > 45) }
}
let flock = CommandLine.arguments.contains("--flock")
let gallery = CommandLine.arguments.contains("--gallery")
let width = flock ? 740 : octopus ? 1260 : candy ? 800 : whip ? 1280 : gallery ? 1360 : 680
let height = flock ? 520 : octopus ? 640 : candy ? 560
  : gallery ? (renderStyles.count + 1) / 2 * 248 : whip ? 1200 : 790
let g = CGContext(
  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
g.setFillColor(CGColor(gray: 0.9, alpha: 1))
g.fill(CGRect(x: 0, y: 0, width: width, height: height))
let single: Style = CommandLine.arguments.contains("--tentacle") ? .tentacle : .coral
if whip {
  let p = Point(x: 620, y: 386)
  let hit = Smack(point: p, start: 1)
  for (i, time) in [0.0, 0.55, 1.0, 1.19, 1.29, 1.465].enumerated() {
    g.saveGState()
    g.translateBy(x: Double(i % 2) * 640, y: Double(2 - i / 2) * 400)
    g.scaleBy(x: 0.64, y: 0.64)
    let size = CGSize(width: 1000, height: 625)
    g.clip(to: CGRect(origin: .zero, size: size))
    Whip(size: size, target: p, time: time, smack: time < 1 ? nil : hit,
         power: hold.power(at: time)).draw(g)
    g.setFillColor(CGColor(gray: 0, alpha: 1))
    g.fillEllipse(in: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
    g.restoreGState()
  }
} else if candy {
  for (i, time) in [0.0, 0.08, 0.205, 0.42].enumerated() {
    var motion = Motion(size: CGSize(width: width, height: height))
    motion.bottomOnly = true
    let p = Point(x: 130 + i * 200, y: height - 92)
    for _ in 0..<120 { motion.step(target: p, dt: 1 / 60) }
    CandyCane(motion, time: time, smack: Smack(point: p, start: 0)).draw(g)
    g.setFillColor(CGColor(gray: 0, alpha: 1))
    g.fillEllipse(in: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4))
  }
} else if octopus || flock {
  let time = Double(CommandLine.arguments.last!) ?? 8
  if flock {
    g.translateBy(x: 370 - scene.tip.x, y: 260 - scene.tip.y)
    flockPose(at: time).draw(g)
  } else {
    Octopus(scene, time: time).draw(g)
  }
  g.setFillColor(CGColor(gray: 0, alpha: 1))
  g.fillEllipse(in: CGRect(x: scene.tip.x - 3, y: scene.tip.y - 3, width: 6, height: 6))
} else {
  let lengths =
    gallery ? Array(repeating: 580.0, count: renderStyles.count) : [580.0, 380, 110, 25]
  for (i, d) in lengths.enumerated() {
    g.saveGState()
    if gallery {
      g.translateBy(x: Double(i % 2) * 680, y: Double(height - (i / 2 + 1) * 248))
      g.setFillColor(color([0xf5e6d6, 0xd9e8ea, 0xe0e8f7, 0xf5eede, 0xe7dbd1, 0xf6e1e5, 0x18212e][i]))
      let rays = renderStyles[i].rawValue == "Tracers"
      g.fill(CGRect(x: 0, y: 0, width: rays ? 1360 : 680, height: 248))
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false)
      (renderStyles[i].rawValue as NSString).draw(at: Point(x: 28, y: 195), withAttributes: [
        .font: NSFont.systemFont(ofSize: 25, weight: .semibold),
        .foregroundColor: rays ? NSColor.white : NSColor(calibratedWhite: 0.15, alpha: 1)
      ])
      NSGraphicsContext.restoreGraphicsState()
      #if !REFERENCE
      if rays {
        var effect = Tracers(random: SceneRandom().value)
        _ = effect.update(cursor: Point(x: 680, y: 110), area: CGRect(x: 100, y: 0, width: 1200, height: 245),
                          amount: 1, clicked: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: false)
        effect.draw(g)
        NSGraphicsContext.restoreGraphicsState()
        g.restoreGState()
        continue
      }
      #endif
      g.clip(to: CGRect(x: 0, y: 0, width: 680, height: 192))
    }
    let y = gallery ? (renderStyles[i] == .octopus ? 86.0 : 98.0) : 688 - Double(i) * 195
    g.translateBy(x: d, y: y)
    if gallery && renderStyles[i] == .candyCane {
      g.translateBy(x: 380 - d, y: 66)
      CandyCane(root: Point(x: 0, y: -280), target: .zero, time: 0, smack: nil).draw(g)
    } else if gallery && renderStyles[i] == .whip {
      let p = Point(x: d, y: 90)
      g.translateBy(x: -p.x, y: -p.y)
      Whip(size: CGSize(width: 680, height: 380), target: p, time: 0).draw(g)
      g.translateBy(x: p.x, y: p.y)
    } else if gallery && renderStyles[i] == .flock {
      g.translateBy(x: 340 - d, y: 0)
      g.clip(to: CGRect(x: -340, y: -90, width: 680, height: 180))
      g.scaleBy(x: 0.68, y: 0.68)
      g.translateBy(x: -scene.tip.x, y: -scene.tip.y)
      flockPose(at: 3.5).draw(g)
      g.translateBy(x: scene.tip.x, y: scene.tip.y)
    } else if gallery && renderStyles[i] == .octopus {
      g.translateBy(x: -d, y: -86)
      g.clip(to: CGRect(x: 0, y: 0, width: 680, height: 180))
      g.scaleBy(x: 0.54, y: 0.54)
      Octopus(scene, time: 8).draw(g)
      g.translateBy(x: scene.tip.x, y: scene.tip.y)
    } else {
      drawArm(
        g, reach: d, time: Double(i) * 2 + 0.4, speed: 0,
        style: gallery ? renderStyles[i] : single)
    }
    g.setFillColor(CGColor(gray: 0, alpha: 1))
    g.fillEllipse(in: CGRect(x: -2, y: -2, width: 4, height: 4))
    g.restoreGState()
  }
}
try NSBitmapImageRep(cgImage: g.makeImage()!).representation(using: .png, properties: [:])!.write(
  to: URL(fileURLWithPath: CommandLine.arguments[1]))
