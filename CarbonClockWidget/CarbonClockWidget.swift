import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct CarbonClockEntry: TimelineEntry {
    let date: Date
    let settings: ClockSettings
    let position: ClockSettings.WidgetPosition
    let backgroundImage: UIImage?
}

struct CarbonClockProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CarbonClockEntry {
        CarbonClockEntry(
            date: Date(),
            settings: ClockSettings(),
            position: .top,
            backgroundImage: nil
        )
    }

    func snapshot(for configuration: CarbonClockConfigIntent, in context: Context) async -> CarbonClockEntry {
        let settings = ClockSettings.load()
        let position = configuration.position.resolvedPosition(defaultPosition: settings.selectedPosition)
        let image = settings.backgroundMode == .wallpaper
            ? AppGroupResolver.loadCroppedImage(for: position)
            : nil

        return CarbonClockEntry(
            date: Date(),
            settings: settings,
            position: position,
            backgroundImage: image
        )
    }

    func timeline(for configuration: CarbonClockConfigIntent, in context: Context) async -> Timeline<CarbonClockEntry> {
        let settings = ClockSettings.load()
        let position = configuration.position.resolvedPosition(defaultPosition: settings.selectedPosition)
        let image = settings.backgroundMode == .wallpaper
            ? AppGroupResolver.loadCroppedImage(for: position)
            : nil

        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let currentMinuteStart = calendar.date(from: components) ?? now

        var entries: [CarbonClockEntry] = []
        entries.reserveCapacity(60)

        for minuteOffset in 0..<60 {
            if let entryDate = calendar.date(byAdding: .minute, value: minuteOffset, to: currentMinuteStart) {
                entries.append(
                    CarbonClockEntry(
                        date: entryDate,
                        settings: settings,
                        position: position,
                        backgroundImage: image
                    )
                )
            }
        }

        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct CarbonClockWidgetEntryView: View {
    let entry: CarbonClockEntry

    var body: some View {
        OverlappingClockView(
            date: entry.date,
            settings: entry.settings,
            backgroundImage: entry.backgroundImage,
            includeBackground: false
        )
        .containerBackground(for: .widget) {
            if entry.settings.backgroundMode == .wallpaper, let bg = entry.backgroundImage {
                Image(uiImage: bg)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.black
            }
        }
    }
}

struct CarbonClockWidget: Widget {
    let kind: String = "CarbonClockWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: CarbonClockConfigIntent.self,
            provider: CarbonClockProvider()
        ) { entry in
            CarbonClockWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("CarbonClock")
        .description("Крупные белые часы без фона в стиле SF Rounded.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct CarbonClockWidgetBundle: WidgetBundle {
    var body: some Widget {
        CarbonClockWidget()
    }
}
