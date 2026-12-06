import UIKit

enum WallpaperCropper {
    private struct CropSpec {
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat
    }

    /// Normalizes EXIF orientation so pixel coordinates always match upright screen orientation.
    static func normalizedUpImage(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up {
            return image
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// Saves the original screenshot and generates cropped JPEG slices for all 3 medium widget positions.
    @discardableResult
    static func saveAndCropAllPositions(from rawImage: UIImage, settings: ClockSettings) -> Bool {
        let upright = normalizedUpImage(rawImage)
        let savedOriginal = AppGroupResolver.saveJPEG(upright, to: AppGroupResolver.originalWallpaperURL, quality: 0.92)
        let cropped = recropAllPositions(from: upright, settings: settings)
        return savedOriginal && cropped
    }

    /// Crops a single position slice from any screenshot image.
    static func cropSingle(
        from rawImage: UIImage,
        position: ClockSettings.WidgetPosition,
        settings: ClockSettings
    ) -> UIImage? {
        let upright = normalizedUpImage(rawImage)
        guard let cgImage = upright.cgImage else { return nil }
        let rect = cropRect(
            imageWidth: CGFloat(cgImage.width),
            imageHeight: CGFloat(cgImage.height),
            position: position,
            settings: settings
        )
        guard let croppedCG = cgImage.cropping(to: rect) else { return nil }
        return UIImage(cgImage: croppedCG, scale: 1.0, orientation: .up)
    }

    /// Re-crops all 3 positions from an already-normalized upright image using updated alignment settings.
    @discardableResult
    static func recropAllPositions(from uprightImage: UIImage, settings: ClockSettings) -> Bool {
        var allSucceeded = true
        for position in ClockSettings.WidgetPosition.allCases {
            guard let croppedUI = cropSingle(from: uprightImage, position: position, settings: settings) else {
                allSucceeded = false
                continue
            }
            let targetURL = AppGroupResolver.cropFileURL(for: position)
            if !AppGroupResolver.saveJPEG(croppedUI, to: targetURL, quality: 0.90) {
                allSucceeded = false
            }
        }
        return allSucceeded
    }

    private static func cropRect(
        imageWidth: CGFloat,
        imageHeight: CGFloat,
        position: ClockSettings.WidgetPosition,
        settings: ClockSettings
    ) -> CGRect {
        let baseSpec = baseCropSpec(
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            position: position,
            layoutMode: settings.iconLayoutMode
        )

        let scale = max(0.85, min(1.15, CGFloat(settings.cropScale)))
        let scaledW = baseSpec.width * scale
        let scaledH = baseSpec.height * scale

        let centerX = baseSpec.x + baseSpec.width / 2.0 + CGFloat(settings.offsetX)
        let centerY = baseSpec.y + baseSpec.height / 2.0 + CGFloat(settings.offsetY)

        var originX = centerX - scaledW / 2.0
        var originY = centerY - scaledH / 2.0

        let clampedW = min(scaledW, imageWidth)
        let clampedH = min(scaledH, imageHeight)

        originX = max(0, min(originX, imageWidth - clampedW))
        originY = max(0, min(originY, imageHeight - clampedH))

        return CGRect(
            x: originX.rounded(),
            y: originY.rounded(),
            width: clampedW.rounded(),
            height: clampedH.rounded()
        )
    }

    private static func baseCropSpec(
        imageWidth: CGFloat,
        imageHeight: CGFloat,
        position: ClockSettings.WidgetPosition,
        layoutMode: ClockSettings.IconLayoutMode
    ) -> CropSpec {
        // Exact pixel coordinates for iPhone 15 / 14 Pro / 15 Pro / 16 (1179 x 2556 px).
        let refW: CGFloat = 1179.0
        let refH: CGFloat = 2556.0

        let refSpec: CropSpec
        switch layoutMode {
        case .standard:
            let w: CGFloat = 1014.0
            let h: CGFloat = 474.0
            let x: CGFloat = 82.5
            let y: CGFloat
            switch position {
            case .top: y = 237.0
            case .middle: y = 855.0
            case .bottom: y = 1473.0
            }
            refSpec = CropSpec(x: x, y: y, width: w, height: h)

        case .large:
            let w: CGFloat = 1080.0
            let h: CGFloat = 507.0
            let x: CGFloat = 49.5
            let y: CGFloat
            switch position {
            case .top: y = 210.0
            case .middle: y = 852.0
            case .bottom: y = 1494.0
            }
            refSpec = CropSpec(x: x, y: y, width: w, height: h)
        }

        if abs(imageWidth - refW) < 2 && abs(imageHeight - refH) < 2 {
            return refSpec
        }

        // Proportional fallback for any other iPhone screen resolution.
        let scaleX = imageWidth / refW
        let scaleY = imageHeight / refH
        return CropSpec(
            x: refSpec.x * scaleX,
            y: refSpec.y * scaleY,
            width: refSpec.width * scaleX,
            height: refSpec.height * scaleY
        )
    }
}
