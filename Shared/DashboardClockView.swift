import SwiftUI
import UIKit

struct DashboardClockView: View {
    let date: Date
    let settings: ClockSettings
    let weather: WeatherSnapshot?
    let barMode: ClockSettings.DashboardBarMode
    let batteryPercent: Int?
    let backgroundImage: UIImage?
    var includeBackground: Bool = true

    private static let ruWeekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private static let ruMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "MMM"
        return formatter
    }()

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let fontSize = min(
                height * (barMode == .hidden ? 0.68 : 0.56),
                width * 0.34
            ) * CGFloat(settings.fontScale)

            ZStack {
                if includeBackground {
                    backgroundLayer
                }

                VStack(spacing: 0) {
                    topRow
                    Spacer(minLength: 2)
                    OverlappingDigitsRow(
                        date: date,
                        fontSize: fontSize,
                        opacity: settings.opacity,
                        overlap: settings.overlap,
                        use24Hour: settings.use24Hour
                    )
                    Spacer(minLength: 2)
                    if barMode != .hidden {
                        bottomBarRow
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 13)
            }
            .frame(width: width, height: height)
            .clipped()
        }
    }

    @ViewBuilder
    private var backgroundLayer: some View {
        if settings.backgroundMode == .wallpaper, let image = backgroundImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Color.black
        }
    }

    private var topRow: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(formattedRussianDate)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Color.white.opacity(0.82))
                .lineLimit(1)

            Spacer(minLength: 6)

            if let weather {
                HStack(spacing: 5) {
                    Image(systemName: weather.sfSymbolName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.90))
                    Text(weather.formattedTemp)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.92))
                    Text(weather.cityName)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.68))
                        .lineLimit(1)
                }
            } else {
                let yearInfo = yearProgressMetrics
                Text("\(yearInfo.year) • \(Int((yearInfo.progress * 100).rounded()))%")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.75))
                    .lineLimit(1)
            }
        }
    }

    private var bottomBarRow: some View {
        let metric = resolvedBottomMetric

        return HStack(spacing: 10) {
            GeometryReader { barGeo in
                let clamped = max(0.0, min(1.0, metric.progress))
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.20))
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.85))
                        .frame(width: max(4, barGeo.size.width * CGFloat(clamped)))
                }
            }
            .frame(height: 4)

            Text(metric.label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.75))
                .fixedSize()
        }
    }

    private var formattedRussianDate: String {
        let dayNumber = Calendar.current.component(.day, from: date)
        let weekday = Self.ruWeekdayFormatter.string(from: date)
            .replacingOccurrences(of: ".", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        let month = Self.ruMonthFormatter.string(from: date)
            .replacingOccurrences(of: ".", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        return "\(weekday) • \(dayNumber) \(month)"
    }

    private var dayProgressValue: Double {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let elapsed = date.timeIntervalSince(startOfDay)
        return max(0.0, min(1.0, elapsed / 86_400.0))
    }

    private var yearProgressMetrics: (year: Int, progress: Double) {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: date)
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        let totalDays = calendar.range(of: .day, in: .year, for: date)?.count ?? 365
        let progress = max(0.0, min(1.0, Double(dayOfYear) / Double(totalDays)))
        return (year, progress)
    }

    private var resolvedBottomMetric: (progress: Double, label: String) {
        switch barMode {
        case .dayProgress:
            let pct = Int((dayProgressValue * 100).rounded())
            return (dayProgressValue, "ДЕНЬ \(pct)%")
        case .yearProgress:
            let info = yearProgressMetrics
            let pct = Int((info.progress * 100).rounded())
            return (info.progress, "\(info.year) • \(pct)%")
        case .battery:
            if let pct = batteryPercent {
                let clamped = max(0, min(100, pct))
                return (Double(clamped) / 100.0, "ЗАРЯД \(clamped)%")
            } else {
                let pct = Int((dayProgressValue * 100).rounded())
                return (dayProgressValue, "ДЕНЬ \(pct)%")
            }
        case .hidden:
            return (0, "")
        }
    }
}
