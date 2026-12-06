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

struct CarbonClockConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Позиция часов"
    static var description = IntentDescription("Выберите расположение виджета, чтобы фон точно совпал с обоями.")

    @Parameter(title: "Позиция на экране", default: .auto)
    var position: WidgetPositionChoice
}
