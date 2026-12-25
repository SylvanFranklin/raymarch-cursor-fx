import Foundation

enum EffectRequest {
  static func name(for url: URL) -> String? {
    guard url.scheme == "raymarch-cursor-fx" || url.scheme == "sylvan-tentacle",
          url.host == "effects", url.pathComponents.count == 2 else { return nil }
    let name = url.lastPathComponent.replacingOccurrences(of: "-", with: " ")
    return name == "None" || Style(rawValue: name) != nil ? name : nil
  }

  static func migratePreferences(to defaults: UserDefaults) {
    guard defaults.object(forKey: "SelectedEffect") == nil,
          let old = defaults.persistentDomain(forName: "local.sylvan.Tentacle") else { return }
    for key in ["CursorStyle", "CursorEffectsDisabled", "HideWhenIdle"] where defaults.object(forKey: key) == nil {
      if let value = old[key] { defaults.set(value, forKey: key) }
    }
  }
}
