import Foundation

enum EffectRequest {
  /// Only a shortcut asks to toggle. Resolve against the live selection here, so
  /// consecutive presses do not have to wait for cross-process preferences to sync.
  static func name(for url: URL, current: String? = nil) -> String? {
    guard url.scheme == "raymarch-cursor-fx" || url.scheme == "sylvan-tentacle",
          url.host == "effects", url.pathComponents.count == 2 else { return nil }
    let name = url.lastPathComponent.replacingOccurrences(of: "-", with: " ")
    guard name == "None" || Style(rawValue: name) != nil else { return nil }
    if url.scheme == "raymarch-cursor-fx", url.query == "toggle=1", name == current { return "None" }
    return name
  }

  static func migratePreferences(to defaults: UserDefaults) {
    guard defaults.object(forKey: "SelectedEffect") == nil,
          let old = defaults.persistentDomain(forName: "local.sylvan.Tentacle") else { return }
    for key in ["CursorStyle", "CursorEffectsDisabled", "HideWhenIdle"] where defaults.object(forKey: key) == nil {
      if let value = old[key] { defaults.set(value, forKey: key) }
    }
  }
}
