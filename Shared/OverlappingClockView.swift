import SwiftUI
import UIKit

struct OverlappingDigitsRow: View {
    let date: Date
    let fontSize: CGFloat
    let opacity: Double
    let overlap: Double
    let use24Hour: Bool

    private static let formatter24: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HHmm"
        return formatter
    }()

    private static let formatter12: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "hhmm"
        return formatter
    }()

    private var digitCharacters: [String] {
        let formatter = use24Hour ? Self.formatter24 : Self.formatter12
        let raw = formatter.string(from: date)
        let chars = raw.map { String($0) }
        if chars.count == 4 {
            return chars
        }
        return ["1", "6", "5", "5"]
    }

    var body: some View {
        let negativeSpacing = -fontSize * CGFloat(overlap)
        let digits = digitCharacters

        HStack(alignment: .center, spacing: negativeSpacing) {
            digitText(digits[0], opacity: opacity * 0.85)
                .zIndex(1)

            digitText(digits[1], opacity: opacity)
                .zIndex(2)

            colonView
                .zIndex(4)

            digitText(digits[2], opacity: opacity * 0.85)
                .zIndex(1)

            digitText(digits[3], opacity: opacity)
                .zIndex(2)
        }
    }

    private func digitText(_ text: String, opacity: Double) -> some View {
        Text(text)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(Color.white.opacity(opacity))
            .lineLimit(1)
            .fixedSize()
    }

    private var colonView: some View {
        let dotDiameter = fontSize * 0.21
        let dotSpacing = fontSize * 0.14
        let dotOpacity = min(1.0, opacity + 0.08)

        return VStack(spacing: dotSpacing) {
            colonDot(diameter: dotDiameter, opacity: dotOpacity)
            colonDot(diameter: dotDiameter, opacity: dotOpacity)
        }
        .padding(.horizontal, fontSize * 0.01)
    }

    private func colonDot(diameter: CGFloat, opacity: Double) -> some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(opacity),
                        Color(white: 0.72).opacity(opacity)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: diameter, height: diameter)
            .shadow(color: Color.black.opacity(0.32), radius: 5, x: 0, y: 2)
    }
}

struct OverlappingClockView: View {
    let date: Date
    let settings: ClockSettings
    let backgroundImage: UIImage?
    var includeBackground: Bool = true

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let fontSize = min(height * 0.92, width * 0.43) * CGFloat(settings.fontScale)

            ZStack {
                if includeBackground {
                    backgroundLayer
                }

                OverlappingDigitsRow(
                    date: date,
                    fontSize: fontSize,
                    opacity: settings.opacity,
                    overlap: settings.overlap,
                    use24Hour: settings.use24Hour
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
}
