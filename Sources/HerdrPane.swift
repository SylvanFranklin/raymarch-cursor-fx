import AppKit

/// Herdr's window reports focus, while its layout and local core hold the split trees.
/// Resolve them during the windup, off the display link.
enum HerdrPane {
  static let bundleID = "dev.herdr.app"

  /// Keep identity as well as bounds. Two tabs can occupy the exact same pixels.
  struct Target: Equatable {
    let window, rect: CGRect
    let tab, pane, socket: String
  }

  struct Status: Decodable {
    let tab, focused_pane, layout: String
    let zoom: Double
    let overlays: [String]?
  }

  private struct ViewState: Decodable {
    struct Tab: Decodable { let zoomed: String? }
    let tabs: [String: Tab]
  }

  private struct Document: Decodable {
    struct Space: Decodable { let tabs: [Tab] }
    struct Tab: Decodable { let id: String; let root: Node }
    let spaces: [Space]
  }

  private struct Core: Decodable {
    struct Record: Decodable { let value: Document }
    let app: Record
    enum CodingKeys: String, CodingKey { case app = "herdr-app" }
  }

  struct Span: Decodable {
    let px, weight: Double?
  }

  struct Saved: Decodable {
    let size: Span?
    let hidden: Bool?
    let active: String?
  }

  struct LayoutState: Decodable { let nodes: [String: Saved]? }

  /// WindowServer reports positions from the top left of the primary screen. The
  /// cursor canvases use AppKit points with the origin at its bottom left.
  static func onScreen(_ rect: CGRect, primaryHeight: Double) -> CGRect {
    CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
  }

  static func current(for pid: pid_t) -> Target? {
    guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                  kCGNullWindowID) as? [[String: Any]],
          let window = windows.first(where: {
            ($0[kCGWindowOwnerPID as String] as? Int32) == pid &&
            ($0[kCGWindowLayer as String] as? Int) == 0
          }), let raw = window[kCGWindowBounds as String] as? NSDictionary,
          let bounds = CGRect(dictionaryRepresentation: raw) else { return nil }
    let env = ProcessInfo.processInfo.environment
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let config = env["XDG_CONFIG_HOME"] ?? home + "/.config"
    let app = env["HERDR_APP_HOME"] ?? config + "/herdr-app"
    let state = env["XDG_STATE_HOME"] ?? home + "/.local/state"
    return resolve(in: bounds, app: URL(fileURLWithPath: app),
                   core: URL(fileURLWithPath: state + "/herdr-core/default/docs.json"))
  }

  static func resolve(in window: CGRect, app: URL, core: URL) -> Target? {
    let decoder = JSONDecoder()
    func load<T: Decodable>(_ type: T.Type, _ file: URL) -> T? {
      try? decoder.decode(type, from: Data(contentsOf: file))
    }
    let socket = app.appendingPathComponent("herdr-app.sock").path
    guard let status: Status = request(["status": true], at: socket),
          status.overlays?.isEmpty != false,
          !status.layout.isEmpty, !status.layout.contains("/"),
          let view = load(ViewState.self, app.appendingPathComponent("view.json")),
          let state = view.tabs[status.tab],
          let layout = load(Node.self, app.appendingPathComponent("layouts/\(status.layout).json")),
          let doc = load(Core.self, core),
          let tab = doc.app.value.spaces.lazy.flatMap(\.tabs).first(where: { $0.id == status.tab }) else {
      return nil
    }
    let stateURL = app.appendingPathComponent("layouts/.state/\(status.layout).json")
    let saved = load(LayoutState.self, stateURL)?.nodes ?? [:]
    guard let pane = rect(status: status, window: window, layout: layout, saved: saved,
                          tab: tab.root, zoomed: state.zoomed) else { return nil }
    return Target(window: window, rect: pane, tab: status.tab, pane: status.focused_pane, socket: socket)
  }

  /// The same local, one-line requests as herdr-app status and herdr-app shot.
  static func request<Reply: Decodable>(_ command: [String: Any], at path: String,
                                        timeout: Int32 = 45_000) -> Reply? {
    var address = sockaddr_un()
    let bytes = Array(path.utf8) + [0]
    guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { return nil }
    address.sun_family = sa_family_t(AF_UNIX)
    address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
    let socket = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
    guard socket >= 0 else { return nil }
    defer { close(socket) }
    var yes: Int32 = 1
    var limit = timeval(tv_sec: 0, tv_usec: timeout)
    guard setsockopt(socket, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout.size(ofValue: yes))) == 0,
          setsockopt(socket, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout.size(ofValue: limit))) == 0,
          setsockopt(socket, SOL_SOCKET, SO_SNDTIMEO, &limit, socklen_t(MemoryLayout.size(ofValue: limit))) == 0
    else { return nil }
    let size = socklen_t(address.sun_len)
    let connected = withUnsafePointer(to: &address) { pointer in
      pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(socket, $0, size) }
    }
    guard connected == 0 else { return nil }
    guard var message = try? JSONSerialization.data(withJSONObject: command) else { return nil }
    message.append(10)
    guard message.withUnsafeBytes({ send(socket, $0.baseAddress, $0.count, 0) }) == message.count else {
      return nil
    }
    var reply = Data()
    var buffer = [UInt8](repeating: 0, count: 4096)
    while reply.count < 65536 {
      let count = recv(socket, &buffer, buffer.count, 0)
      guard count > 0 else { return nil }
      reply.append(buffer, count: count)
      if reply.last == 10 { return try? JSONDecoder().decode(Reply.self, from: reply) }
    }
    return nil
  }

  struct Node: Decodable {
    struct Line: Decodable { let width: Double? }
    struct Header: Decodable {
      let height: Double?
      let position, reveal: String?

      func body(in rect: CGRect, zoom: Double) -> CGRect {
        let h = (height ?? 30) * zoom
        guard h >= 0, rect.height > h else { return .zero }
        return CGRect(x: rect.minX, y: rect.minY + (position == "bottom" ? 0 : h),
                      width: rect.width, height: rect.height - h)
      }
    }
    struct Content: Decodable {
      struct Frame: Decodable {
        let gap: Double?
        let border, focus: Line?
        let header: Header?
        let lone, focus_lone: Bool?
      }
      let tab: String?
      let pane: Frame?
    }
    struct Padding: Decodable {
      let x, y: Double
      init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if let all = try? value.decode(Double.self) { x = all; y = all }
        else {
          let pair = try value.decode([Double].self)
          guard pair.count == 2 else {
            throw DecodingError.dataCorruptedError(in: value, debugDescription: "Expected two padding values")
          }
          x = pair[1]; y = pair[0]
        }
      }
    }
    let id, type: String
    let active: String?
    let hidden: Bool?
    let size: Span?
    let min, max, gap: Double?
    let padding: Padding?
    let border, divider: Line?
    let header: Header?
    let children: [Node]?
    let content: Content?

    var blockCount: Int {
      if type == "block" { return 1 }
      return children?.reduce(0) { $0 + $1.blockCount } ?? 0
    }
  }

  /// The layout's active tab slot is in window coordinates, with y increasing downwards.
  static func rect(status: Status, window: CGRect, layout: Node, saved: [String: Saved],
                   tab: Node, zoomed: String?) -> CGRect? {
    guard status.overlays?.isEmpty != false, (0.1...10).contains(status.zoom),
          !window.isEmpty, !status.focused_pane.isEmpty else { return nil }
    let chrome = Tree(zoom: status.zoom, saved: saved, paneGap: 0)
    guard let (slot, frame) = chrome.find(layout, in: window, matching: { $0.content?.tab == "active" }) else {
      return nil
    }
    let split = tab.blockCount > 1
    let style = (split || slot.content?.pane?.lone == true) ? slot.content?.pane : nil
    let panes = Tree(zoom: status.zoom, saved: [:], paneGap: style?.gap ?? 0)
    guard let (_, pane) = panes.find(tab, in: frame, matching: { $0.id == status.focused_pane }) else {
      return nil
    }
    if let zoomed, zoomed != status.focused_pane { return nil }
    var result = (zoomed == nil ? pane : frame).intersection(window)
    if let style {
      let showFocus = style.focus_lone != false || (split && zoomed == nil)
      let line = showFocus ? style.focus ?? style.border : style.border
      let border = (line?.width ?? 0) * status.zoom
      guard result.width > 2 * border, result.height > 2 * border else { return nil }
      result = result.insetBy(dx: border, dy: border)
      if let header = style.header, header.reveal != "hover" {
        result = header.body(in: result, zoom: status.zoom)
      }
    }
    // Keep rounding at physical pixel boundaries on the pane's side of a divider.
    guard result.width > 4, result.height > 4 else { return nil }
    return result.insetBy(dx: 1, dy: 1)
  }

  private struct Tree {
    let zoom: Double
    let saved: [String: Saved]
    let paneGap: Double

    func find(_ node: Node, in rect: CGRect, matching: (Node) -> Bool) -> (Node, CGRect)? {
      guard !(saved[node.id]?.hidden ?? node.hidden ?? false), !rect.isEmpty else { return nil }
      let border = node.border?.width ?? 0
      let dx = (border + (node.padding?.x ?? 0)) * zoom
      let dy = (border + (node.padding?.y ?? 0)) * zoom
      guard rect.width > 2 * dx, rect.height > 2 * dy else { return nil }
      var box = rect.insetBy(dx: dx, dy: dy)
      if node.type == "block" { return matching(node) ? (node, box) : nil }
      guard let children = node.children else { return nil }
      let visible = children.filter { !(saved[$0.id]?.hidden ?? $0.hidden ?? false) }
      if node.type == "stack" {
        let active = saved[node.id]?.active ?? node.active
        guard let child = visible.first(where: { $0.id == active }) ?? visible.first else { return nil }
        if let header = node.header { box = header.body(in: box, zoom: zoom) }
        return find(child, in: box, matching: matching)
      }
      guard node.type == "row" || node.type == "column", !visible.isEmpty else { return nil }
      let row = node.type == "row"
      let gap = ((node.gap ?? paneGap) + (node.divider?.width ?? 0)) * zoom
      let space = (row ? box.width : box.height) - Double(visible.count - 1) * gap
      guard space > 0 else { return nil }
      var cursor = row ? box.minX : box.minY
      for (child, span) in zip(visible, spans(visible, space: space)) {
        var part = box
        if row { part.origin.x = cursor; part.size.width = span }
        else { part.origin.y = cursor; part.size.height = span }
        if span > 0, let found = find(child, in: part.intersection(box), matching: matching) {
          return found
        }
        cursor += span + gap
      }
      return nil
    }

    /// Fixed panels take their pixels first. Herdr keeps the original grow factors
    /// when a sibling reaches a limit, which can leave unused space at the end.
    private func spans(_ nodes: [Node], space: Double) -> [Double] {
      let sizes = nodes.map { saved[$0.id]?.size ?? $0.size }
      var widths = [Double](repeating: 0, count: nodes.count)
      var free = space
      var flexible = [Int]()
      func constrained(_ i: Int, _ length: Double) -> Double {
        min((nodes[i].max ?? .infinity) * zoom, max((nodes[i].min ?? 0) * zoom, length))
      }
      for i in nodes.indices {
        if let fixed = sizes[i]?.px {
          widths[i] = constrained(i, fixed * zoom)
          free -= widths[i]
        } else { flexible.append(i) }
      }
      func weight(_ i: Int) -> Double { sizes[i]?.weight ?? 1 }
      let initial = max(0, free)
      let original = flexible.reduce(0.0) { $0 + weight($1) }
      while !flexible.isEmpty {
        let total = flexible.reduce(0.0) { $0 + weight($1) }
        guard total > 0, original > 0 else { break }
        let available = min(max(0, free), initial * total / original)
        var under = Set<Int>(), over = Set<Int>()
        var adjustment = 0.0
        for i in flexible {
          let share = available * weight(i) / total
          widths[i] = constrained(i, share)
          adjustment += widths[i] - share
          if share < widths[i] { under.insert(i) }
          if share > widths[i] { over.insert(i) }
        }
        if adjustment == 0 { break }
        let limited = adjustment > 0 ? under : over
        if limited.isEmpty { break }
        for i in limited { free -= widths[i] }
        flexible.removeAll { limited.contains($0) }
      }
      return widths
    }
  }
}
