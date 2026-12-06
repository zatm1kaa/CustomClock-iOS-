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

    enum DashboardBarMode: String, CaseIterable, Codable, Identifiable {
        case dayProgress
        case yearProgress
        case battery
        case hidden

        var id: String { rawValue }

        var title: String {
            switch self {
            case .dayProgress: return "Прогресс дня"
            case .yearProgress: return "Прогресс года"
            case .battery: return "Батарея"
            case .hidden: return "Скрыть"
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
    var dashboardBarMode: DashboardBarMode = .dayProgress
    var weatherCity: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        selectedPosition = try container.decodeIfPresent(WidgetPosition.self, forKey: .selectedPosition) ?? .top
        iconLayoutMode = try container.decodeIfPresent(IconLayoutMode.self, forKey: .iconLayoutMode) ?? .standard
        backgroundMode = try container.decodeIfPresent(BackgroundMode.self, forKey: .backgroundMode) ?? .wallpaper
        use24Hour = try container.decodeIfPresent(Bool.self, forKey: .use24Hour) ?? true
        opacity = try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.88
        overlap = try container.decodeIfPresent(Double.self, forKey: .overlap) ?? 0.13
        fontScale = try container.decodeIfPresent(Double.self, forKey: .fontScale) ?? 1.0
        offsetX = try container.decodeIfPresent(Double.self, forKey: .offsetX) ?? 0
        offsetY = try container.decodeIfPresent(Double.self, forKey: .offsetY) ?? 0
        cropScale = try container.decodeIfPresent(Double.self, forKey: .cropScale) ?? 1.0
        wallpaperVersion = try container.decodeIfPresent(Int.self, forKey: .wallpaperVersion) ?? 0
        dashboardBarMode = try container.decodeIfPresent(DashboardBarMode.self, forKey: .dashboardBarMode) ?? .dayProgress
        weatherCity = try container.decodeIfPresent(String.self, forKey: .weatherCity) ?? ""
    }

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
