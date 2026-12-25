import AppKit

@main
enum CursorFX {
  @MainActor static func main() {
    // Preserve each Mac's selection, including None, before App reads it on first launch.
    EffectRequest.migratePreferences(to: .standard)
    let app = NSApplication.shared
    let delegate = App()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
}
