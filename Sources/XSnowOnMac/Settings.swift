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

/// User preferences, persisted in UserDefaults. The settings window edits
/// the same keys through @AppStorage, so changes apply live.
final class Settings {
    static let shared = Settings()

    enum Key: String, CaseIterable {
        case snowing, wind, santa, trees, groundSnow, windowSnow, desktopMode, autoBlow
    }

    enum Number: String, CaseIterable {
        /// Multiplier on how fast flakes fall.
        case fallSpeed
        /// Multiplier on flake size.
        case flakeSize
        /// Multiplier on wind and gusts.
        case windStrength
        /// Deepest the snow on the ground can get, in points.
        case groundDepth
        /// Deepest the snow on a window can get, in points.
        case windowDepth
        /// Average minutes between Santa's visits.
        case santaMinutes
        /// Multiplier on tree height.
        case treeSize

        var defaultValue: Double {
            switch self {
            case .fallSpeed, .flakeSize, .windStrength, .treeSize: return 1
            case .groundDepth: return 60
            case .windowDepth: return 16
            case .santaMinutes: return 1.5
            }
        }
    }

    static let intensityKey = "intensity"

    private let defaults = UserDefaults.standard

    private init() {
        var initial: [String: Any] = [
            Key.snowing.rawValue: true,
            Key.wind.rawValue: true,
            Key.santa.rawValue: true,
            Key.trees.rawValue: true,
            Key.groundSnow.rawValue: true,
            Key.windowSnow.rawValue: true,
            Key.desktopMode.rawValue: false,
            Key.autoBlow.rawValue: false,
            Settings.intensityKey: Intensity.medium.rawValue,
        ]
        for n in Number.allCases { initial[n.rawValue] = n.defaultValue }
        defaults.register(defaults: initial)
    }

    func bool(_ key: Key) -> Bool { defaults.bool(forKey: key.rawValue) }

    func toggle(_ key: Key) { defaults.set(!bool(key), forKey: key.rawValue) }

    func number(_ key: Number) -> CGFloat { CGFloat(defaults.double(forKey: key.rawValue)) }

    var intensity: Intensity {
        get { Intensity(rawValue: defaults.integer(forKey: Settings.intensityKey)) ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: Settings.intensityKey) }
    }

    func resetNumbers() {
        for n in Number.allCases { defaults.removeObject(forKey: n.rawValue) }
    }
}
