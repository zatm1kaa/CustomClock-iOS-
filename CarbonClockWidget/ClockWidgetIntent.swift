import AppIntents
import Foundation

enum WidgetPositionChoice: String, AppEnum {
    case auto
    case top
    case middle
    case bottom

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Позиция на экране")
    }

    static var caseDisplayRepresentations: [WidgetPositionChoice: DisplayRepresentation] {
        [
            .auto: DisplayRepresentation(title: "Как в приложении"),
            .top: DisplayRepresentation(title: "Верх"),
            .middle: DisplayRepresentation(title: "Середина"),
            .bottom: DisplayRepresentation(title: "Низ")
        ]
    }

    func resolvedPosition(defaultPosition: ClockSettings.WidgetPosition) -> ClockSettings.WidgetPosition {
        switch self {
        case .auto: return defaultPosition
        case .top: return .top
        case .middle: return .middle
        case .bottom: return .bottom
        }
    }
}

enum WidgetBackgroundChoice: String, AppEnum {
    case auto
    case url
    case pureBlack

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Режим фона")
    }

    static var caseDisplayRepresentations: [WidgetBackgroundChoice: DisplayRepresentation] {
        [
            .auto: DisplayRepresentation(title: "Авто"),
            .url: DisplayRepresentation(title: "По ссылке"),
            .pureBlack: DisplayRepresentation(title: "Чёрный #000000")
        ]
    }
}

enum WidgetIconLayoutChoice: String, AppEnum {
    case standard
    case large

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Размер иконок")
    }

    static var caseDisplayRepresentations: [WidgetIconLayoutChoice: DisplayRepresentation] {
        [
            .standard: DisplayRepresentation(title: "Обычные иконки"),
            .large: DisplayRepresentation(title: "Большие иконки")
        ]
    }

    var toSettingsMode: ClockSettings.IconLayoutMode {
        switch self {
        case .standard: return .standard
        case .large: return .large
        }
    }
}

struct CarbonClockConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Настройки CarbonClock"
    static var description = IntentDescription("Настройте фон по ссылке и стиль часов прямо в параметрах виджета.")

    @Parameter(title: "Режим фона", default: .auto)
    var backgroundMode: WidgetBackgroundChoice

    @Parameter(title: "Ссылка на фон (URL)", default: "")
    var wallpaperURL: String

    @Parameter(title: "Готовая вырезка из приложения", default: true)
    var urlIsPreCropped: Bool

    @Parameter(title: "Позиция на экране", default: .auto)
    var position: WidgetPositionChoice

    @Parameter(title: "Размер иконок", default: .standard)
    var iconLayout: WidgetIconLayoutChoice

    @Parameter(title: "Смещение по вертикали (px)", default: 0)
    var offsetY: Int

    @Parameter(title: "Прозрачность цифр (%)", default: 88)
    var opacityPercent: Int

    @Parameter(title: "Нахлёст цифр (%)", default: 13)
    var overlapPercent: Int

    @Parameter(title: "Размер цифр (%)", default: 100)
    var fontScalePercent: Int

    @Parameter(title: "24-часовой формат", default: true)
    var use24Hour: Bool
}
