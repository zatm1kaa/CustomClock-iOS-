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
        let resolved = await resolveData(for: configuration)
        return CarbonClockEntry(
            date: Date(),
            settings: resolved.settings,
            position: resolved.position,
            backgroundImage: resolved.image
        )
    }

    func timeline(for configuration: CarbonClockConfigIntent, in context: Context) async -> Timeline<CarbonClockEntry> {
        let resolved = await resolveData(for: configuration)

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
                        settings: resolved.settings,
                        position: resolved.position,
                        backgroundImage: resolved.image
                    )
                )
            }
        }

        return Timeline(entries: entries, policy: .atEnd)
    }

    private func resolveData(for configuration: CarbonClockConfigIntent) async -> (
        settings: ClockSettings,
        position: ClockSettings.WidgetPosition,
        image: UIImage?
    ) {
        var effectiveSettings = ClockSettings.load()
        let trimmedURL = configuration.wallpaperURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let useIntentOverrides = !AppGroupResolver.isAppGroupAvailable
            || !trimmedURL.isEmpty
            || configuration.backgroundMode != .auto

        if useIntentOverrides {
            effectiveSettings.opacity = Double(min(100, max(55, configuration.opacityPercent))) / 100.0
            effectiveSettings.overlap = Double(min(24, max(2, configuration.overlapPercent))) / 100.0
            effectiveSettings.fontScale = Double(min(118, max(75, configuration.fontScalePercent))) / 100.0
            effectiveSettings.use24Hour = configuration.use24Hour
            effectiveSettings.iconLayoutMode = configuration.iconLayout.toSettingsMode
            effectiveSettings.offsetY = Double(min(140, max(-140, configuration.offsetY)))
        }

        let position = configuration.position.resolvedPosition(defaultPosition: effectiveSettings.selectedPosition)

        let image: UIImage?
        if configuration.backgroundMode == .pureBlack {
            effectiveSettings.backgroundMode = .pureBlack
            image = nil
        } else if !trimmedURL.isEmpty {
            effectiveSettings.backgroundMode = .wallpaper
            image = await RemoteWallpaperFetcher.loadOrFetchForWidget(
                urlString: trimmedURL,
                isPreCropped: configuration.urlIsPreCropped,
                position: position,
                settings: effectiveSettings
            )
        } else if AppGroupResolver.isAppGroupAvailable && effectiveSettings.backgroundMode == .wallpaper {
            image = AppGroupResolver.loadCroppedImage(for: position)
        } else {
            image = nil
        }

        return (effectiveSettings, position, image)
    }
}

struct CarbonClockWidgetEntryView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: CarbonClockEntry

    var body: some View {
        ZStack {
            if renderingMode != .fullColor,
               entry.settings.backgroundMode == .wallpaper,
               let bg = entry.backgroundImage {
                fullColorWallpaper(bg)
            }

            OverlappingClockView(
                date: entry.date,
                settings: entry.settings,
                backgroundImage: entry.backgroundImage,
                includeBackground: false
            )
        }
        .containerBackground(for: .widget) {
            if renderingMode != .fullColor {
                Color.clear
            } else if entry.settings.backgroundMode == .wallpaper, let bg = entry.backgroundImage {
                fullColorWallpaper(bg)
            } else {
                Color.black
            }
        }
    }

    @ViewBuilder
    private func fullColorWallpaper(_ image: UIImage) -> some View {
        if #available(iOS 18.0, *) {
            Image(uiImage: image)
                .resizable()
                .widgetAccentedRenderingMode(.fullColor)
                .scaledToFill()
        } else {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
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
        CarbonDashboardWidget()
    }
}
