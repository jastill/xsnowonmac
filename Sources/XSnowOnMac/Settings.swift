import Foundation

enum Intensity: Int, CaseIterable {
    case light = 0, medium, heavy, blizzard

    var title: String {
        switch self {
        case .light: return "Light"
        case .medium: return "Medium"
        case .heavy: return "Heavy"
        case .blizzard: return "Blizzard"
        }
    }

    /// Number of flakes per million square points of screen.
    var flakesPerMegapoint: CGFloat {
        switch self {
        case .light: return 60
        case .medium: return 140
        case .heavy: return 280
        case .blizzard: return 550
        }
    }
}

/// User preferences, persisted in UserDefaults.
final class Settings {
    static let shared = Settings()

    enum Key: String, CaseIterable {
        case snowing, wind, santa, trees, groundSnow, windowSnow, desktopMode
    }

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            Key.snowing.rawValue: true,
            Key.wind.rawValue: true,
            Key.santa.rawValue: true,
            Key.trees.rawValue: true,
            Key.groundSnow.rawValue: true,
            Key.windowSnow.rawValue: true,
            Key.desktopMode.rawValue: false,
            "intensity": Intensity.medium.rawValue,
        ])
    }

    func bool(_ key: Key) -> Bool { defaults.bool(forKey: key.rawValue) }

    func toggle(_ key: Key) { defaults.set(!bool(key), forKey: key.rawValue) }

    var intensity: Intensity {
        get { Intensity(rawValue: defaults.integer(forKey: "intensity")) ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "intensity") }
    }
}
