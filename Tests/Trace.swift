import AppKit

// Stream one second of synthetic state at a time from the reference process
// to the new host. No checked-in float dump or dependence on a particular SDK.
private struct Trace {
  var values = [Double]()

  mutating func add(_ point: Point) {
    values.append(point.x)
    values.append(point.y)
  }

  mutating func add(_ rect: CGRect) {
    add(rect.origin)
    values.append(rect.width)
    values.append(rect.height)
  }

  mutating func add(_ motion: Motion) {
    add(motion.anchor)
    add(motion.center)
    add(motion.tip)
    values.append(motion.bend)
    values.append(motion.extensionAmount)
    values.append(Double(motion.edge.rawValue))
    add(motion.area)
  }

  mutating func addShapes(_ motion: Motion, _ cane: Motion, _ time: Double, _ hit: Smack?) {
    let octopus = Octopus(motion, time: time, smack: hit)
    values.append(Double(octopus.followers))
    values.append(octopus.peek)
    for region in octopus.regions { add(region) }
    for arm in octopus.arms { for p in arm { add(p) } }
    let hook = CandyCane(cane, time: time, smack: hit)
    add(hook.tip)
    values.append(hook.angle)
    add(hook.bounds)
    let whip = Whip(motion, time: time, smack: hit, power: 0.67)
    add(whip.bounds)
    values.append(whip.impact)
    for s in whip.sections {
      add(s.center)
      add(s.tangent)
      values.append(s.radius)
    }
    for snake in [true, false] {
      let spine = armSections(
        reach: (motion.anchor - motion.center).length - 96, time: time, speed: 0.34,
        bend: motion.bend, snake: snake, phase: hit?.phase(at: time) ?? .init())
      for s in spine {
        add(s.center)
        add(s.tangent)
        values.append(s.radius)
        values.append(s.roll)
      }
    }
  }

  mutating func flush(reference: Bool, display: CGSize, second: Int) -> Double {
    defer { values.removeAll(keepingCapacity: true) }
    if reference {
      let written = values.withUnsafeBytes { fwrite($0.baseAddress, 1, $0.count, stdout) }
      precondition(written == values.count * MemoryLayout<Double>.size)
      return 0
    }
    var expected = Array(repeating: 0.0, count: values.count)
    let received = expected.withUnsafeMutableBytes { fread($0.baseAddress, 1, $0.count, stdin) }
    precondition(received == values.count * MemoryLayout<Double>.size, "Short reference trace")
    var largest = 0.0
    for i in values.indices {
      let error = abs(values[i] - expected[i])
      // Allow rounding differences between the two math runtimes.
      precondition(error < 1e-8,
        "\(display) second \(second) value \(i) differs, \(values[i]) vs \(expected[i])")
      largest = max(largest, error)
    }
    return largest
  }
}

func checkTraces(reference: Bool) {
  var trace = Trace()
  var count = 0
  var largest = 0.0
  for (width, height, hz) in [
    (1440, 900, 60), (6016, 3384, 120), (900, 1440, 30),
    (5120, 1440, 144), (1280, 720, 240), (7680, 4320, 60),
  ] {
    let size = CGSize(width: width, height: height)
    var time = 65784.0
    var motion = Motion(size: size), cane = motion, flock = Flock()
    cane.bottomOnly = true
    for i in 0..<(72 * hz) {
      let delta = i % 1823 == 100 ? 0.38 : (i % 1603 == 200 ? 0 : 1 / Double(hz))
      time += delta
      let t = Double(i) / Double(hz)
      let target: Point?
      switch i / hz {
      case 7, 17, 18, 68...71: target = nil
      case 31...42, 60...64: target = Point(x: size.width / 2, y: size.height / 2)
      case 45: target = .zero
      case 47: target = Point(x: width - 1, y: height - 1)
      case 50...54: target = Point(x: i % 2 == 0 ? 1 : width - 1, y: i % 3 == 0 ? 1 : height - 1)
      default:
        target = Point(x: size.width * (0.5 + 0.5 * cos(t * 1.78)),
                       y: size.height * (0.5 + 0.5 * sin(t * 2.93)))
      }
      let dt = min(0.05, delta)
      let before = motion.extensionAmount
      motion.update(target: target, now: time, dt: dt, clicked: i == hz * 43)
      cane.update(target: target, now: time, dt: dt, clicked: i == hz * 43)
      trace.add(motion)
      trace.add(cane)
      let focus = motion.extensionAmount > 0 && motion.extensionAmount >= before ? target : nil
      flock.update(target: focus, size: size, time: time, dt: dt)
      let birds = flock.birds
      trace.values.append(Double(birds.count))
      for b in birds {
        trace.values.append(Double(b.id))
        trace.add(b.center)
        trace.add(b.velocity)
        trace.values.append(b.bank)
        trace.values.append(b.rollProgress)
        trace.add(b.exitDirection ?? .zero)
        trace.add(b.bounds)
      }
      if i % (hz / 2) == 0, let target {
        let hit = i % hz == 0 ? Smack(point: target, start: time - 0.18) : nil
        trace.addShapes(motion, cane, time, hit)
      }
      if i % hz == hz - 1 {
        count += trace.values.count
        largest = max(largest, trace.flush(reference: reference, display: size, second: i / hz))
      }
    }
  }
  if !reference {
    precondition(fgetc(stdin) == EOF, "Unconsumed reference data")
    print("Compared \(count) state and shape values at 30–240 Hz. Maximum absolute error \(largest).")
  }
}
