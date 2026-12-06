import Foundation

struct ClockSettings: Codable, Equatable {
    enum WidgetPosition: String, CaseIterable, Codable, Identifiable {
        case top
        case middle
        case bottom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .top: return "Верх"
            case .middle: return "Середина"
            case .bottom: return "Низ"
            }
        }
    }

    enum IconLayoutMode: String, CaseIterable, Codable, Identifiable {
        case standard
        case large

        var id: String { rawValue }

        var title: String {
            switch self {
            case .standard: return "Обычные иконки"
            case .large: return "Большие иконки"
            }
        }
    }

    enum BackgroundMode: String, CaseIterable, Codable, Identifiable {
        case wallpaper
        case pureBlack

        var id: String { rawValue }

        var title: String {
            switch self {
            case .wallpaper: return "Без фона (обои)"
            case .pureBlack: return "Чёрный #000000"
            }
        }
    }

    var selectedPosition: WidgetPosition = .top
    var iconLayoutMode: IconLayoutMode = .standard
    var backgroundMode: BackgroundMode = .wallpaper
    var use24Hour: Bool = true
    var opacity: Double = 0.88
    var overlap: Double = 0.13
    var fontScale: Double = 1.0
    var offsetX: Double = 0
    var offsetY: Double = 0
    var cropScale: Double = 1.0
    var wallpaperVersion: Int = 0

    private static let storageKey = "carbon_clock_settings_v1"

    static func load() -> ClockSettings {
        guard let data = AppGroupResolver.sharedDefaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(ClockSettings.self, from: data) else {
            return ClockSettings()
        }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        AppGroupResolver.sharedDefaults.set(data, forKey: Self.storageKey)
        AppGroupResolver.sharedDefaults.synchronize()
    }
}
