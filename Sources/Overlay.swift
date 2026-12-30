import AppKit
import AVFoundation

final class Canvas: NSView {
  private var scene = coreDefaults.scene
  private let drawing = Drawing()
  private var flock = Flock()
  var tracers = Tracers()
  var tracerArea: CGRect?
  var style = Style.tentacle {
    didSet { scene.pose.style = style.core }
  }
  var motion: Motion {
    get { Motion(value: scene.pose.motion) }
    set { scene.pose.motion = newValue.value }
  }
  var lastTime: Double { scene.pose.time }
  var smack: Smack? {
    let hit = scene.pose.hit
    return hit.target.cg.map { Smack(point: $0, start: hit.start) }
  }
  var prepareCrack: ((Smack, Double) -> Void)?
  var glitch: PaneGlitch? {
    didSet {
      if let oldValue { setNeedsDisplay(oldValue.bounds) }
      if let glitch { setNeedsDisplay(glitch.bounds) }
    }
  }
  var crack: AVAudioPlayer?
  var crackStart = 0.0
  var crackLead = 0.15

  func mouseButton(_ button: Int, down: Bool, point: Point?, time: Double) {
    var target = cfx_Target(point)
    cfx_v1_mouse(&scene, Int32(button), down, &target, time)
    if !coreSucceeded() { reset() }
  }

  private func reset() {
    let size = motion.size, idle = motion.hideWhenIdle
    scene = coreDefaults.scene
    scene.pose.style = style.core
    motion.size = size
    motion.hideWhenIdle = idle
    flock = Flock()
    crack?.stop()
    glitch = nil
    needsDisplay = true
  }

  @objc func tick(_ link: CADisplayLink) {
    guard let window else { return }
    let mouse = NSEvent.mouseLocation
    let target = window.frame.contains(mouse) ? mouse - window.frame.origin : nil
    advance(now: link.targetTimestamp, target: target)
  }

  func advance(now: Double, target: Point?) {
    if let glitch {
      if now >= glitch.start + glitch.duration ||
          NSWorkspace.shared.frontmostApplication?.bundleIdentifier != HerdrPane.bundleID {
        self.glitch = nil
      } else if glitch.frame(at: now) != glitch.frame(at: lastTime) {
        setNeedsDisplay(glitch.bounds)
      }
    }
    let wasVisible = scene.visible
    var pointer = cfx_Target(target)
    var events = cfx_Events()
    cfx_v1_advance(&scene, now, &pointer, &events)
    guard coreSucceeded() else { reset(); return }

    if events.stop_sound { crack?.stop() }
    if events.crack, let hit = smack {
      let power = scene.pose.power
      if let crack {
        crack.stop()
        crack.currentTime = crackStart
        crack.volume = crackStart == 0 ? Float(0.85 + 0.15 * power) : 1
        crack.prepareToPlay()
        // The loudest transient in the bundled recording is 150 ms in.
        let delay = max(0, hit.start - CACurrentMediaTime() + Smack.contact - crackLead)
        crack.play(atTime: crack.deviceCurrentTime + delay)
      }
      prepareCrack?(hit, power)
    }

    guard events.redraw else { return }
    if style == .tracers {
      if tracers.update(cursor: target, area: tracerArea ?? bounds, amount: scene.pose.motion.amount,
                        clicked: smack?.start == now) {
        needsDisplay = true
      }
    } else if style == .flock {
      flock.regions.forEach { setNeedsDisplay($0) }
      flock.update(target: events.flock_target.cg, size: motion.size, time: now, dt: events.dt)
      flock.regions.forEach { setNeedsDisplay($0) }
    } else {
      if wasVisible { drawing.regions.forEach { setNeedsDisplay($0) } }
      if scene.visible {
        drawing.sample(scene.pose)
        drawing.regions.forEach { setNeedsDisplay($0) }
      }
    }
  }

  override func draw(_ rect: NSRect) {
    guard let g = NSGraphicsContext.current?.cgContext else { return }
    g.clear(rect)
    glitch?.draw(g, at: lastTime)
    if style == .tracers { tracers.draw(g) }
    else if style == .flock { flock.draw(g) }
    else if scene.visible { drawing.draw(g, style: style) }
  }
}

final class App: NSObject, NSApplicationDelegate {
  var overlays = [(NSWindow, CADisplayLink)]()
  private var clickMonitor: Any?
  var item: NSStatusItem!
  var visible = !UserDefaults.standard.bool(forKey: "CursorEffectsDisabled")
  var style = Style(rawValue: UserDefaults.standard.string(forKey: "CursorStyle") ?? "") ?? .coral
  var selected: String { visible ? style.rawValue : "None" }
  let idleKey = "HideWhenIdle"
  let glitchKey = "HerdrWhipGlitch"
  let distortKey = "HerdrWhipDistortContents"
  private var glitchItem, distortItem: NSMenuItem?
  private var exportingFrame = false
  var glitchesEnabled: Bool { UserDefaults.standard.bool(forKey: glitchKey) }
  var distortContents: Bool { UserDefaults.standard.bool(forKey: distortKey) }
  var hideWhenIdle: Bool { UserDefaults.standard.bool(forKey: idleKey) }
  func applicationDidFinishLaunching(_ notification: Notification) {
    UserDefaults.standard.register(defaults: [idleKey: true, glitchKey: true])
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    item.button?.toolTip = "Raymarch: Cursor"
    let menu = NSMenu()
    for (title, action, key) in [
      ("Hide", #selector(toggle), "h"), ("Quit Raymarch: Cursor", #selector(quit), "q"),
    ] {
      menu.addItem(withTitle: title, action: action, keyEquivalent: key).target = self
    }
    let idle = menu.insertItem(
      withTitle: "Hide After \(Motion.idleSeconds) Seconds of Inactivity",
      action: #selector(toggleIdle(_:)),
      keyEquivalent: "", at: 1)
    idle.target = self
    idle.state = hideWhenIdle ? .on : .off
    menu.insertItem(.separator(), at: 2)
    for (i, choice) in Style.allCases.enumerated() {
      let entry = menu.insertItem(
        withTitle: choice.rawValue, action: #selector(selectStyle(_:)), keyEquivalent: "", at: 3 + i
      )
      entry.target = self
      entry.representedObject = choice.rawValue
    }
    let none = menu.insertItem(
      withTitle: "None", action: #selector(selectStyle(_:)), keyEquivalent: "",
      at: 3 + Style.allCases.count)
    none.target = self
    none.representedObject = "None"
    menu.insertItem(.separator(), at: 4 + Style.allCases.count)
    let glitch = menu.insertItem(withTitle: "Glitch Active Herdr Pane", action: #selector(toggleGlitch(_:)),
                                 keyEquivalent: "", at: 2)
    glitch.target = self
    glitch.state = glitchesEnabled ? .on : .off
    glitchItem = glitch
    let distort = menu.insertItem(withTitle: "Distort Herdr Text and Graphics", action: #selector(toggleDistortion(_:)),
                                  keyEquivalent: "", at: 3)
    distort.indentationLevel = 1
    distort.toolTip = "Use a temporary image of Herdr’s window to distort the focused pane on each crack."
    distort.target = self
    distort.state = distortContents ? .on : .off
    distortItem = distort
    item.menu = menu
    updateMenu()
    refresh()
  }
  func application(_ application: NSApplication, open urls: [URL]) {
    // A cold launch has no visible effect yet, even if it saved this style on quit.
    var current = item == nil ? nil : selected
    for url in urls {
      guard let effect = EffectRequest.name(for: url, current: current) else { continue }
      select(effect)
      current = selected
    }
  }
  func updateMenu() {
    UserDefaults.standard.set(selected, forKey: "SelectedEffect")
    glitchItem?.isHidden = style != .whip
    distortItem?.isHidden = style != .whip || !glitchesEnabled
    let icon =
      switch style {
      case .tracers: "🎯"
      case .whip: "➰"
      case .candyCane: "🍬"
      case .flock: "🕊️"
      case .tentacle, .octopus: "🐙"
      default: "🐍"
      }
    item.button?.title = visible ? icon : "⊘"
    item.menu?.items.first?.title = (visible ? "Hide " : "Show ") + style.rawValue
    for entry in item.menu?.items ?? [] {
      if let name = entry.representedObject as? String {
        entry.state = name == selected ? .on : .off
      }
    }
  }
  @objc func selectStyle(_ sender: NSMenuItem) {
    select(sender.title)
  }
  func select(_ name: String) {
    if let choice = Style(rawValue: name) {
      style = choice
      UserDefaults.standard.set(style.rawValue, forKey: "CursorStyle")
      visible = true
    } else if name == "None" {
      visible = false
    } else {
      return
    }
    UserDefaults.standard.set(!visible, forKey: "CursorEffectsDisabled")
    if item != nil {
      updateMenu()
      refresh()
    }
  }
  @objc func toggleIdle(_ sender: NSMenuItem) {
    let enabled = !hideWhenIdle
    UserDefaults.standard.set(enabled, forKey: idleKey)
    sender.state = enabled ? .on : .off
    for (window, _) in overlays {
      (window.contentView as? Canvas)?.motion.hideWhenIdle = enabled
    }
  }
  @objc func toggleGlitch(_ sender: NSMenuItem) {
    let enabled = !glitchesEnabled
    UserDefaults.standard.set(enabled, forKey: glitchKey)
    sender.state = enabled ? .on : .off
    distortItem?.isHidden = !enabled
  }
  @objc func toggleDistortion(_ sender: NSMenuItem) {
    let enabled = !distortContents
    UserDefaults.standard.set(enabled, forKey: distortKey)
    sender.state = enabled ? .on : .off
  }

  private func striking(_ hit: Smack, on canvas: Canvas, in pid: pid_t) -> Bool {
    canvas.smack?.start == hit.start && canvas.window?.isVisible == true &&
      glitchesEnabled && visible && style == .whip &&
      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
  }

  /// Start early, never queue a backlog of window exports, and check focus again
  /// after measuring the pane. The display link and the sound never wait on PNG I/O.
  private func prepareFrame(_ hit: Smack, power: Double, canvas: Canvas,
                            pid: pid_t) -> Task<(HerdrPane.Target, HerdrFrame)?, Never>? {
    guard distortContents, !exportingFrame else { return nil }
    exportingFrame = true
    return Task { @MainActor [weak self, weak canvas] in
      defer { self?.exportingFrame = false }
      let measured = await Task.detached(priority: .userInitiated) { HerdrPane.current(for: pid) }.value
      guard let self, let canvas, let target = measured, self.distortContents,
            self.striking(hit, on: canvas, in: pid),
            let height = NSScreen.screens.first?.frame.maxY,
            NSScreen.screens.contains(where: {
              $0.frame.intersects(HerdrPane.onScreen(target.rect, primaryHeight: height))
            }),
            CACurrentMediaTime() < hit.start + Smack.contact else { return nil }
      let image = await Task.detached(priority: .userInitiated) {
        HerdrFrame.capture(target, power: power)
      }.value
      guard let image else { return nil }
      return (target, image)
    }
  }

  /// Stop a brief freeze-frame from following the user into another tab or a
  /// resized split. Recheck metadata only, for the few frames the image is visible.
  @MainActor private func watchPane(_ target: HerdrPane.Target, pid: pid_t, contact: Double, end: Double) async {
    while CACurrentMediaTime() + 0.045 < end {
      try? await Task.sleep(for: .milliseconds(45))
      let views = overlays.compactMap { $0.0.contentView as? Canvas }.filter { $0.glitch?.start == contact }
      if views.isEmpty { return }
      let active = glitchesEnabled && distortContents && NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
      let latest = active ? await Task.detached { HerdrPane.current(for: pid) }.value : nil
      if latest != target {
        for view in views where view.glitch?.start == contact { view.glitch = nil }
        return
      }
    }
  }

  /// Gate the result on the actual strike. A new click, leaving the display
  /// or changing effects can cancel a swing before contact.
  func prepareGlitch(_ hit: Smack, power: Double, canvas: Canvas) {
    guard glitchesEnabled, let front = NSWorkspace.shared.frontmostApplication,
          front.bundleIdentifier == HerdrPane.bundleID, let window = canvas.window,
          let primaryHeight = NSScreen.screens.first?.frame.maxY else { return }
    let pid = front.processIdentifier
    let point = window.frame.origin + hit.point
    let contact = hit.start + Smack.contact
    let frame = prepareFrame(hit, power: power, canvas: canvas, pid: pid)
    // Sample focus near contact so a click that changed panes has taken effect.
    let delay = max(0, contact - CACurrentMediaTime() - (frame == nil ? 0.035 : 0.004))
    Task { @MainActor [weak self, weak canvas] in
      try? await Task.sleep(for: .seconds(delay))
      guard let self, let canvas, self.striking(hit, on: canvas, in: pid) else { return }
      let measured = await Task.detached(priority: .userInitiated) { HerdrPane.current(for: pid) }.value
      guard let target = measured else { return }
      let bounds = HerdrPane.onScreen(target.rect, primaryHeight: primaryHeight)
      var burst = PaneGlitch(bounds: bounds, point: point, start: contact, power: power)
      try? await Task.sleep(for: .seconds(max(0, contact - CACurrentMediaTime())))
      guard self.striking(hit, on: canvas, in: pid), CACurrentMediaTime() - contact < 0.06 else { return }
      for (window, _) in self.overlays {
        (window.contentView as? Canvas)?.glitch = burst.local(to: window.frame)
      }

      // A different tab can have the same rectangle. Never paint its text.
      guard let frame, let (original, image) = await frame.value, original == target,
            self.distortContents, self.striking(hit, on: canvas, in: pid),
            CACurrentMediaTime() - contact < 0.08 else { return }
      burst.contents = image
      for (window, _) in self.overlays {
        guard let view = window.contentView as? Canvas, view.glitch?.start == contact else { continue }
        view.glitch?.contents = image
      }
      await self.watchPane(target, pid: pid, contact: contact, end: contact + burst.duration)
    }
  }
  @objc func quit() { NSApp.terminate(nil) }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    toggle()
    return false
  }
  @objc func toggle() {
    select(visible ? "None" : style.rawValue)
  }
  func applicationDidChangeScreenParameters(_ notification: Notification) { refresh() }
  func refresh() {
    for (window, link) in overlays {
      (window.contentView as? Canvas)?.crack?.stop()
      link.invalidate()
      window.orderOut(nil)
    }
    overlays.removeAll()
    if let clickMonitor {
      NSEvent.removeMonitor(clickMonitor)
      self.clickMonitor = nil
    }
    guard visible else { return }
    if style != .flock {
      var mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
      if style == .whip { mask.formUnion([.leftMouseUp, .rightMouseUp]) }
      clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask)
      {
        [weak self] event in
        guard let self else { return }
        let point =
          event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
        let down = event.type == .leftMouseDown || event.type == .rightMouseDown
        // A drag can cross displays. Track its duration everywhere, but only
        // strike on the display containing the release.
        for (window, _) in overlays {
          let local = window.frame.contains(point) ? point - window.frame.origin : nil
          (window.contentView as? Canvas)?.mouseButton(
            event.buttonNumber, down: down, point: local, time: event.timestamp)
        }
      }
    }
    for screen in NSScreen.screens {
      let w = NSWindow(
        contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
      w.isOpaque = false
      w.backgroundColor = .clear
      w.hasShadow = false
      w.ignoresMouseEvents = true
      w.level = .screenSaver
      w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
      let canvas = Canvas(frame: NSRect(origin: .zero, size: screen.frame.size))
      canvas.style = style
      canvas.tracerArea = screen.visibleFrame.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
      if style == .whip {
        canvas.prepareCrack = { [weak self, weak canvas] hit, power in
          if let canvas { self?.prepareGlitch(hit, power: power, canvas: canvas) }
        }
        let recording = Bundle.main.url(forResource: "Whip", withExtension: "wav")
        // Play only the closing snap of the local shutter if no clip is bundled.
        let url = recording ?? URL(fileURLWithPath:
          "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif")
        if recording == nil {
          canvas.crackStart = 0.197
          canvas.crackLead = 0.025
        }
        canvas.crack = try? AVAudioPlayer(contentsOf: url)
        canvas.crack?.prepareToPlay()
      }
      canvas.motion.size = screen.frame.size
      canvas.motion.hideWhenIdle = hideWhenIdle
      w.contentView = canvas
      w.setFrame(screen.frame, display: true)
      w.orderFrontRegardless()
      let link = w.displayLink(target: canvas, selector: #selector(Canvas.tick(_:)))
      link.add(to: .main, forMode: .common)
      overlays.append((w, link))
    }
  }
}
