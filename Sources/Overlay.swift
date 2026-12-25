import AppKit
import AVFoundation

final class Canvas: NSView {
  var style = Style.tentacle
  var motion = Motion(size: .zero)
  private var octopus: Octopus?
  private var pendingClick: (point: Point, power: Double)?
  private(set) var smack: Smack?
  var prepareCrack: ((Smack, Double) -> Void)?
  var glitch: PaneGlitch? {
    didSet {
      if let oldValue { setNeedsDisplay(oldValue.bounds) }
      if let glitch { setNeedsDisplay(glitch.bounds) }
    }
  }
  private var hold: WhipHold?
  private var strikePower = 0.0
  private var whip: Whip?
  private var cane: CandyCane?
  var crack: AVAudioPlayer?
  var crackStart = 0.0
  var crackLead = 0.15
  private var flock = Flock()
  var lastTime = 0.0

  func mouseButton(_ button: Int, down: Bool, point: Point?, time: Double) {
    guard style == .whip else {
      if down, let point { pendingClick = (point, 0) }
      return
    }
    if down {
      guard hold == nil || hold?.button == button else { return }
      hold = WhipHold(button: button, start: time)
    } else if let hold, hold.button == button {
      self.hold = nil
      if let point { pendingClick = (point, hold.power(at: time)) }
    }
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
    let dt = min(0.05, max(0, now - lastTime))
    lastTime = now
    let old = armArea
    let previousAmount = motion.extensionAmount
    let holding = target != nil ? hold : nil
    motion.update(target: target, now: now, dt: dt, clicked: pendingClick != nil || holding != nil)
    if style == .flock {
      flock.regions.forEach { setNeedsDisplay($0) }
      let retreating = motion.extensionAmount == 0 || motion.extensionAmount < previousAmount
      flock.update(target: retreating ? nil : target, size: motion.size, time: now, dt: dt)
      flock.regions.forEach { setNeedsDisplay($0) }
      return
    }
    if let pendingClick {
      self.pendingClick = nil
      strikePower = pendingClick.power
      if let crack {
        crack.stop()
        crack.currentTime = crackStart
        crack.volume = crackStart == 0 ? Float(0.85 + 0.15 * strikePower) : 1
        crack.prepareToPlay()
        // Start the swish early so the loudest transient lands on the contact frame.
        let delay = max(0, now - CACurrentMediaTime() + Smack.contact - crackLead)
        crack.play(atTime: crack.deviceCurrentTime + delay)
      }
      let hit = Smack(point: pendingClick.point, start: now)
      smack = hit
      if style == .whip, target != nil { prepareCrack?(hit, strikePower) }
    }
    if let smack, now - smack.start >= Smack.duration || target == nil {
      self.smack = nil
      if target == nil { crack?.stop() }
    }
    if let smack {
      // Let the rest of the body catch up after a click wakes a hidden arm.
      motion.extensionAmount = max(motion.extensionAmount, clamp((now - smack.start) / 0.36))
    }
    if style == .candyCane {
      if let cane { setNeedsDisplay(cane.bounds) }
      cane = motion.extensionAmount > 0 ? CandyCane(motion, time: now, smack: smack) : nil
      if let cane { setNeedsDisplay(cane.bounds) }
      return
    }
    if style == .whip {
      let charging = holding?.power(at: now) ?? 0
      if let holding {
        motion.extensionAmount = max(motion.extensionAmount, clamp((now - holding.start) / 0.36))
        if charging > 0 { smack = nil }
      }
      if smack != nil { motion.extensionAmount = max(motion.extensionAmount, strikePower) }
      // Retraction leaves the grip parked on the active display. A static
      // handle needs no redraw until the pointer moves or changes displays.
      let show = target != nil || motion.extensionAmount > 0
      if previousAmount == 0 && motion.extensionAmount == 0 && show == (whip != nil) { return }
      if let whip { setNeedsDisplay(whip.bounds) }
      whip = show ? Whip(motion, time: now, smack: smack, power: smack == nil ? charging : strikePower) : nil
      if let whip { setNeedsDisplay(whip.bounds) }
      return
    }
    if style == .octopus {
      octopus?.regions.forEach { setNeedsDisplay($0) }
      octopus = motion.extensionAmount > 0 ? Octopus(motion, time: now, smack: smack) : nil
      octopus?.regions.forEach { setNeedsDisplay($0) }
      return
    }
    if !old.isEmpty { setNeedsDisplay(old) }
    if !armArea.isEmpty { setNeedsDisplay(armArea) }
  }
  private var armArea: CGRect {
    guard style == .tentacle || style == .coral else { return .zero }
    return motion.area(including: smack?.point)
  }
  override func draw(_ rect: NSRect) {
    guard let g = NSGraphicsContext.current?.cgContext else { return }
    g.clear(rect)
    glitch?.draw(g, at: lastTime)
    if style == .flock { return flock.draw(g) }
    if let whip { return whip.draw(g) }
    guard motion.extensionAmount > 0 else { return }
    if let cane { return cane.draw(g) }
    if let octopus { return octopus.draw(g) }
    let phase = smack?.phase(at: lastTime) ?? .init()
    let click = smack?.point ?? motion.center
    let p = motion.center + (click - motion.center) * phase.strike
    let axis = p - motion.anchor
    g.saveGState()
    g.translateBy(x: p.x, y: p.y)
    g.rotate(by: atan2(axis.y, axis.x))
    drawArm(
      g, reach: (p - motion.anchor).length - 96, time: lastTime, speed: motion.speed,
      bend: motion.bend, style: style, phase: phase)
    g.restoreGState()
    if let smack {
      Smack.drawImpact(g, at: click, progress: smack.impact(at: lastTime), ink: color(0x68221d))
    }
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
  private var glitchItem: NSMenuItem?
  var glitchesEnabled: Bool { UserDefaults.standard.bool(forKey: glitchKey) }
  var hideWhenIdle: Bool { UserDefaults.standard.bool(forKey: idleKey) }
  func applicationDidFinishLaunching(_ notification: Notification) {
    UserDefaults.standard.register(defaults: [idleKey: true, glitchKey: true])
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    item.button?.toolTip = "Raymarch Cursor FX"
    let menu = NSMenu()
    for (title, action, key) in [
      ("Hide", #selector(toggle), "h"), ("Quit Raymarch Cursor FX", #selector(quit), "q"),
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
    let icon =
      switch style {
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
  }

  /// Query once during windup, then gate the result on the actual strike. A new
  /// click, leaving the display or changing effects can cancel a swing before contact.
  func prepareGlitch(_ hit: Smack, power: Double, canvas: Canvas) {
    guard glitchesEnabled, let front = NSWorkspace.shared.frontmostApplication,
          front.bundleIdentifier == HerdrPane.bundleID, let window = canvas.window,
          let primaryHeight = NSScreen.screens.first?.frame.maxY else { return }
    let pid = front.processIdentifier
    let point = window.frame.origin + hit.point
    let contact = hit.start + Smack.contact
    // Sample focus near contact so a click that changed panes has taken effect.
    let delay = max(0, contact - CACurrentMediaTime() - 0.035)
    DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) { [weak self, weak canvas] in
      guard let rect = HerdrPane.current(for: pid) else { return }
      let bounds = HerdrPane.onScreen(rect, primaryHeight: primaryHeight)
      let burst = PaneGlitch(bounds: bounds, point: point, start: contact, power: power)
      DispatchQueue.main.asyncAfter(deadline: .now() + max(0, contact - CACurrentMediaTime())) {
        guard let self, let canvas, canvas.smack?.start == hit.start, canvas.window?.isVisible == true,
              self.glitchesEnabled, self.visible, self.style == .whip,
              CACurrentMediaTime() - contact < 0.06,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
        for (window, _) in self.overlays {
          (window.contentView as? Canvas)?.glitch = burst.local(to: window.frame)
        }
      }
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
      canvas.motion.bottomOnly = style == .candyCane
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
