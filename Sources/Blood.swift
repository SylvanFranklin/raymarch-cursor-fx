import CoreGraphics

typealias Point = CGPoint
func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }

func color(_ hex: Int) -> CGColor {
  CGColor(
    srgbRed: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
    blue: Double(hex & 255) / 255, alpha: 1)
}

// The generated C types are plain values. No Blood allocation or borrowed
// pointer survives a call. The library records a trap on the calling thread.
let coreDefaults: cfx_Defaults = {
  var defaults = cfx_Defaults()
  cfx_v1_defaults(&defaults)
  precondition(coreSucceeded())
  return defaults
}()

@inline(__always) func coreSucceeded() -> Bool {
  let code = cfx_rt_last_trap_code()
  guard code != 0 else { return true }
  let message = cfx_rt_last_trap_msg().map { String(cString: $0) } ?? "unknown trap"
  assertionFailure("Cursor FX Blood trap \(code) – \(message)")
  return false
}

extension cfx_Point {
  init(_ p: Point) { self.init(x: p.x, y: p.y) }
  var cg: Point { Point(x: x, y: y) }
}

extension cfx_Size {
  init(_ size: CGSize) { self.init(width: size.width, height: size.height) }
}

extension cfx_Rect {
  var cg: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

extension cfx_Target {
  init(_ p: Point?) { self.init(present: p != nil, point: cfx_Point(p ?? .zero)) }
  var cg: Point? { present ? point.cg : nil }
}

extension cfx_Span {
  var range: Range<Int> { Int(first)..<Int(first + count) }
}

// Swift imports fixed C arrays as homogeneous tuples. Rebind only for the
// duration of the read and derive the capacity from the generated C layout.
func withElements<Tuple, Element, Result>(
  _ tuple: Tuple, of type: Element.Type, _ body: (UnsafeBufferPointer<Element>) -> Result
) -> Result {
  let count = MemoryLayout<Tuple>.size / MemoryLayout<Element>.stride
  return withUnsafePointer(to: tuple) { base in
    base.withMemoryRebound(to: Element.self, capacity: count) {
      body(UnsafeBufferPointer(start: $0, count: count))
    }
  }
}

extension Array {
  mutating func ensureCapacity(_ required: UInt64, fillingWith value: @autoclosure () -> Element) {
    guard required > count else { return }
    let capacity = Swift.max(Int(required), count * 2)
    self = Array(repeating: value(), count: capacity)
  }
}

extension cfx_Line {
  func add(to g: CGContext) {
    g.move(to: start.cg)
    g.addLine(to: end.cg)
  }
}

extension cfx_Quadratic {
  func add(to g: CGContext) {
    g.move(to: start.cg)
    g.addQuadCurve(to: end.cg, control: control.cg)
  }
}
