import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct CarbonDashboardEntry: TimelineEntry {
    let date: Date
    let settings: ClockSettings
    let weather: WeatherSnapshot?
    let barMode: ClockSettings.DashboardBarMode
    let batteryPercent: Int?
    let backgroundImage: UIImage?
}

struct CarbonDashboardProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CarbonDashboardEntry {
        CarbonDashboardEntry(
            date: Date(),
            settings: ClockSettings(),
            weather: WeatherSnapshot(
                temperatureC: 4,
                apparentTempC: 2,
                weatherCode: 2,
                isDay: true,
                cityName: "Киев",
                fetchedAt: Date()
            ),
            barMode: .dayProgress,
            batteryPercent: 85,
            backgroundImage: nil
        )
    }

    func snapshot(for configuration: CarbonDashboardConfigIntent, in context: Context) async -> CarbonDashboardEntry {
        let resolved = await resolveData(for: configuration)
        return CarbonDashboardEntry(
            date: Date(),
            settings: resolved.settings,
            weather: resolved.weather,
            barMode: resolved.barMode,
            batteryPercent: resolved.batteryPercent,
            backgroundImage: resolved.image
        )
    }

    func timeline(for configuration: CarbonDashboardConfigIntent, in context: Context) async -> Timeline<CarbonDashboardEntry> {
        let resolved = await resolveData(for: configuration)

        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let currentMinuteStart = calendar.date(from: components) ?? now

        var entries: [CarbonDashboardEntry] = []
        entries.reserveCapacity(60)

        for minuteOffset in 0..<60 {
            if let entryDate = calendar.date(byAdding: .minute, value: minuteOffset, to: currentMinuteStart) {
                entries.append(
                    CarbonDashboardEntry(
                        date: entryDate,
                        settings: resolved.settings,
                        weather: resolved.weather,
                        barMode: resolved.barMode,
                        batteryPercent: resolved.batteryPercent,
                        backgroundImage: resolved.image
                    )
                )
            }
        }

        return Timeline(entries: entries, policy: .atEnd)
    }

    private func resolveData(for configuration: CarbonDashboardConfigIntent) async -> (
        settings: ClockSettings,
        weather: WeatherSnapshot?,
        barMode: ClockSettings.DashboardBarMode,
        batteryPercent: Int?,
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
        let barMode = useIntentOverrides ? configuration.bottomBar.toSettingsMode : effectiveSettings.dashboardBarMode

        let trimmedCity = configuration.city.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveCity = !trimmedCity.isEmpty
            ? trimmedCity
            : effectiveSettings.weatherCity.trimmingCharacters(in: .whitespacesAndNewlines)

        async let weatherTask = WeatherService.loadOrFetch(city: effectiveCity)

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

        let weather = await weatherTask

        UIDevice.current.isBatteryMonitoringEnabled = true
        let rawBattery = UIDevice.current.batteryLevel
        let batteryPercent: Int? = rawBattery >= 0 ? Int((rawBattery * 100).rounded()) : nil

        return (effectiveSettings, weather, barMode, batteryPercent, image)
    }
}

struct CarbonDashboardWidgetEntryView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: CarbonDashboardEntry

    var body: some View {
        ZStack {
            if renderingMode != .fullColor,
               entry.settings.backgroundMode == .wallpaper,
               let bg = entry.backgroundImage {
                fullColorWallpaper(bg)
            }

            DashboardClockView(
                date: entry.date,
                settings: entry.settings,
                weather: entry.weather,
                barMode: entry.barMode,
                batteryPercent: entry.batteryPercent,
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

struct CarbonDashboardWidget: Widget {
    let kind: String = "CarbonDashboardWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: CarbonDashboardConfigIntent.self,
            provider: CarbonDashboardProvider()
        ) { entry in
            CarbonDashboardWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("CarbonClock Дашборд")
        .description("Часы SF Rounded, дата, погода и полоса прогресса дня/года.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}
