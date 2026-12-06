import SwiftUI
import UIKit

struct OverlappingClockView: View {
    let date: Date
    let settings: ClockSettings
    let backgroundImage: UIImage?
    var includeBackground: Bool = true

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
        let formatter = settings.use24Hour ? Self.formatter24 : Self.formatter12
        let raw = formatter.string(from: date)
        let chars = raw.map { String($0) }
        if chars.count == 4 {
            return chars
        }
        return ["1", "6", "5", "5"]
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let fontSize = min(height * 0.90, width * 0.31) * CGFloat(settings.fontScale)
            let negativeSpacing = -fontSize * CGFloat(settings.overlap)
            let digits = digitCharacters

            ZStack {
                if includeBackground {
                    backgroundLayer
                }

                HStack(alignment: .center, spacing: negativeSpacing) {
                    digitText(digits[0], opacity: settings.opacity * 0.85, fontSize: fontSize)
                        .zIndex(1)

                    digitText(digits[1], opacity: settings.opacity, fontSize: fontSize)
                        .zIndex(2)

                    colonView(fontSize: fontSize)
                        .zIndex(4)

                    digitText(digits[2], opacity: settings.opacity * 0.85, fontSize: fontSize)
                        .zIndex(1)

                    digitText(digits[3], opacity: settings.opacity, fontSize: fontSize)
                        .zIndex(2)
                }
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

    private func digitText(_ text: String, opacity: Double, fontSize: CGFloat) -> some View {
        Text(text)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(Color.white.opacity(opacity))
            .lineLimit(1)
            .fixedSize()
    }

    private func colonView(fontSize: CGFloat) -> some View {
        let dotDiameter = fontSize * 0.21
        let dotSpacing = fontSize * 0.14
        let dotOpacity = min(1.0, settings.opacity + 0.08)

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
