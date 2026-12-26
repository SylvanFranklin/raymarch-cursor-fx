import AppKit

// Present the original Swift test and gallery vocabulary over the same
// generated C values and drawing buffers used by the display link.
func * (a: Point, b: Double) -> Point { Point(x: a.x * b, y: a.y * b) }
extension CGPoint {
  var length: Double { hypot(x, y) }
}
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

enum Edge: Int { case bottom, right, top, left }

struct Perimeter {
  let size: CGSize
  let radius = coreDefaults.radius
  var length: Double {
    var size = cfx_Size(size), entry = cfx_Entry()
    let length = cfx_v1_perimeter(&size, 0, &entry)
    precondition(coreSucceeded())
    return length
  }
}

struct OctopusEntry {
  let edge, inward: Point
  init(_ path: Perimeter, _ position: Double) {
    var size = cfx_Size(path.size), entry = cfx_Entry()
    cfx_v1_perimeter(&size, position, &entry)
    precondition(coreSucceeded())
    edge = entry.edge.cg
    inward = entry.inward.cg
  }
}

extension Motion {
  init(size: CGSize) {
    self.init(value: coreDefaults.scene.pose.motion)
    self.size = size
  }

  private var projection: (cfx_Guide, CGRect) {
    var motion = value, click = cfx_Target(), guide = cfx_Guide(), bounds = cfx_Rect()
    cfx_v1_guide(&motion, &click, &guide, &bounds)
    precondition(coreSucceeded())
    return (guide, bounds.cg)
  }
  var center: Point { projection.0.center.cg }
  var anchor: Point { projection.0.anchor.cg }
  var bend: Double { projection.0.bend }
  var area: CGRect { projection.1 }
  var tip: Point { value.tip.cg }
  var edge: Edge { Edge(rawValue: Int(value.edge))! }
  var extensionAmount: Double { value.amount }

  mutating func step(target: Point?, dt: Double) {
    var target = cfx_Target(target)
    cfx_v1_track(&value, &target, 0, dt, cfx_Activity(cfx_Activity_Step))
    precondition(coreSucceeded())
  }

  mutating func update(target: Point?, now: Double, dt: Double, clicked: Bool = false) {
    var target = cfx_Target(target)
    let activity = clicked ? cfx_Activity_Click : cfx_Activity_Pointer
    cfx_v1_track(&value, &target, now, dt, cfx_Activity(activity))
    precondition(coreSucceeded())
  }
}

extension Smack {
  typealias Phase = cfx_Phase
  var core: cfx_Smack { cfx_Smack(target: cfx_Target(point), start: start) }
  func phase(at time: Double, delay: Double = 0, strength: Double = 1) -> Phase {
    var hit = core, phase = Phase()
    cfx_v1_phase(&hit, time, delay, strength, &phase)
    precondition(coreSucceeded())
    return phase
  }
}

struct Neck {
  let length, time: Double
  let snake: Bool
  private func sample(_ d: Double) -> (span: Double, offset: Double) {
    var neck = cfx_Neck()
    let offset = cfx_v1_neck(length, time, snake, d, &neck)
    precondition(coreSucceeded())
    return (neck.span, offset)
  }
  var span: Double { sample(0).span }
  func offset(_ d: Double) -> Double { sample(d).offset }
}

struct Section {
  let center, tangent: Point
  let radius, roll: Double
  init(_ s: cfx_Section) {
    center = s.center.cg
    tangent = s.tangent.cg
    radius = s.radius
    roll = s.roll
  }
}

private extension Drawing {
  convenience init(_ style: Style, _ motion: Motion, _ time: Double, _ smack: Smack?, power: Double = 0) {
    self.init()
    sample(cfx_Pose(style: style.core, motion: motion.value, time: time,
                    hit: smack?.core ?? cfx_Smack(), power: power))
  }

  convenience init(arm: cfx_Arm) {
    self.init()
    var plan = cfx_Layout()
    plan.pose.style = arm.snake ? Style.coral.core : Style.tentacle.core
    plan.arm = arm
    sample(plan)
  }
  var spine: [Section] { sections.prefix(Int(frame.counts.sections)).map(Section.init) }
}

func armSections(reach: Double, time: Double, speed: Double, bend: Double, snake: Bool,
                 phase: Smack.Phase) -> [Section] {
  Drawing(arm: cfx_Arm(reach: reach, time: time, speed: speed, bend: bend, snake: snake, phase: phase)).spine
}

func drawArm(_ g: CGContext, reach: Double, time: Double, speed: Double, bend: Double = 0,
             style: Style = .tentacle, phase: Smack.Phase = .init()) {
  let arm = cfx_Arm(reach: reach, time: time, speed: speed, bend: bend, snake: style == .coral, phase: phase)
  Drawing(arm: arm).drawArm(g)
}

struct Octopus {
  private let drawing: Drawing
  let arms: [[Point]]
  var followers: Int { Int(drawing.frame.octopus.followers) }
  var peek: Double { drawing.frame.octopus.peek }
  var regions: [CGRect] { drawing.regions }

  init(_ motion: Motion, time: Double, smack: Smack? = nil) {
    let image = Drawing(.octopus, motion, time, smack)
    drawing = image
    let body = image.frame.octopus
    arms = withElements(body.limbs, of: cfx_Limb.self) { limbs in
      limbs.prefix(Int(body.count)).map { arm in
        image.sections[arm.spine.range].map { $0.center.cg }
      }
    }
  }

  func draw(_ g: CGContext) { drawing.drawOctopus(g) }
}

extension Flock {
  struct Bird {
    let pose: cfx_BirdPose
    var id: Int { Int(pose.bird.id) }
    var center: Point { pose.bird.center.cg }
    var velocity: Point { pose.bird.velocity.cg }
    var bank: Double { pose.bird.bank }
    var rollProgress: Double { pose.bird.roll_progress }
    var exitDirection: Point? { pose.bird.departing ? pose.bird.course.cg : nil }
    var bounds: CGRect { pose.bounds.cg }
  }
  var birds: [Bird] { poses.map(Bird.init) }
}

struct CandyCane {
  private let drawing: Drawing
  var tip: Point { drawing.frame.cane.tip.cg }
  var bounds: CGRect { drawing.frame.cane.bounds.cg }
  var angle: Double { drawing.frame.cane.angle }

  init(_ motion: Motion, time: Double, smack: Smack?) {
    drawing = Drawing(.candyCane, motion, time, smack)
  }

  init(root: Point, target: Point, time: Double, smack: Smack?) {
    var plan = cfx_Layout()
    plan.pose.style = Style.candyCane.core
    plan.pose.time = time
    plan.pose.hit = smack?.core ?? cfx_Smack()
    plan.root = cfx_Point(root)
    plan.target = cfx_Point(target)
    drawing = Drawing()
    drawing.sample(plan)
  }

  func draw(_ g: CGContext) { drawing.drawCane(g) }
}

struct WhipHold {
  let button: Int
  let start: Double
  func power(at time: Double) -> Double {
    let power = cfx_v1_charge(start, time)
    precondition(coreSucceeded())
    return power
  }
}

struct Whip {
  private let drawing: Drawing
  let sections: [Section]
  var bounds: CGRect { drawing.frame.whip.bounds.cg }
  var impact: Double { drawing.frame.impact.progress }

  init(_ motion: Motion, time: Double, smack: Smack?, power: Double = 0) {
    drawing = Drawing(.whip, motion, time, smack, power: power)
    sections = drawing.spine
  }

  init(size: CGSize, target: Point, time: Double, speed: Double = 0,
       extensionAmount: Double = 1, smack: Smack? = nil, power: Double = 0) {
    var motion = Motion(size: size)
    motion.value.tip = cfx_Point(target)
    motion.value.speed = speed
    motion.value.amount = extensionAmount
    self.init(motion, time: time, smack: smack, power: power)
  }

  func draw(_ g: CGContext) { drawing.drawWhip(g) }
}
