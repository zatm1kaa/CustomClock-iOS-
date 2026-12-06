import CryptoKit
import Foundation
import UIKit

enum RemoteWallpaperFetcher {
    enum UploadError: LocalizedError {
        case invalidImageData
        case invalidServerResponse
        case serverRejected(String)

        var errorDescription: String? {
            switch self {
            case .invalidImageData:
                return "Не удалось подготовить JPEG для загрузки."
            case .invalidServerResponse:
                return "Некорректный ответ от сервера catbox.moe."
            case .serverRejected(let detail):
                return "Ошибка загрузки на catbox.moe: \(detail)"
            }
        }
    }

    static func uploadToCatbox(image: UIImage) async throws -> String {
        guard let jpegData = image.jpegData(compressionQuality: 0.90) else {
            throw UploadError.invalidImageData
        }

        let boundary = "Boundary-\(UUID().uuidString)"
        guard let endpoint = URL(string: "https://catbox.moe/user/api.php") else {
            throw UploadError.invalidServerResponse
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"reqtype\"\r\n\r\n".data(using: .utf8)!)
        body.append("fileupload\r\n".data(using: .utf8)!)

        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"fileToUpload\"; filename=\"carbonclock.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(jpegData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw UploadError.invalidServerResponse
        }

        let text = (String(data: data, encoding: .utf8) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard (200..<300).contains(httpResponse.statusCode) else {
            throw UploadError.serverRejected(text.isEmpty ? "HTTP \(httpResponse.statusCode)" : text)
        }

        guard text.hasPrefix("https://") || text.hasPrefix("http://") else {
            throw UploadError.serverRejected(text.isEmpty ? "Пустой ответ" : text)
        }

        return text
    }

    static func loadOrFetchForWidget(
        urlString: String,
        isPreCropped: Bool,
        position: ClockSettings.WidgetPosition,
        settings: ClockSettings
    ) async -> UIImage? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }

        let cacheDir = widgetCacheDirectory()
        let hash = sha256Hex(trimmed)

        if isPreCropped {
            let cachedURL = cacheDir.appendingPathComponent("pre_\(hash).jpg")
            if let existing = UIImage(contentsOfFile: cachedURL.path) {
                return existing
            }
            guard let downloaded = await downloadImage(from: url) else {
                return nil
            }
            let safeImage = downscaleIfNeeded(downloaded, maxDimension: 1600)
            _ = saveJPEG(safeImage, to: cachedURL, quality: 0.88)
            return safeImage
        } else {
            let offsetYInt = Int(settings.offsetY.rounded())
            let cropKey = "crop_\(hash)_\(position.rawValue)_\(settings.iconLayoutMode.rawValue)_\(offsetYInt).jpg"
            let croppedURL = cacheDir.appendingPathComponent(cropKey)
            if let existingCrop = UIImage(contentsOfFile: croppedURL.path) {
                return existingCrop
            }

            let rawURL = cacheDir.appendingPathComponent("raw_\(hash).jpg")
            let rawImage: UIImage
            if let cachedRaw = UIImage(contentsOfFile: rawURL.path) {
                rawImage = cachedRaw
            } else if let downloaded = await downloadImage(from: url) {
                let upright = WallpaperCropper.normalizedUpImage(downloaded)
                _ = saveJPEG(upright, to: rawURL, quality: 0.90)
                rawImage = upright
            } else {
                return nil
            }

            guard let cropped = WallpaperCropper.cropSingle(
                from: rawImage,
                position: position,
                settings: settings
            ) else {
                return nil
            }
            let safeCrop = downscaleIfNeeded(cropped, maxDimension: 1600)
            _ = saveJPEG(safeCrop, to: croppedURL, quality: 0.88)
            return safeCrop
        }
    }

    private static func widgetCacheDirectory() -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("CarbonClockRemoteCache", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func downloadImage(from url: URL) async -> UIImage? {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 12
        let session = URLSession(configuration: config)

        do {
            let (data, response) = try await session.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return nil
            }
            return UIImage(data: data)
        } catch {
            return nil
        }
    }

    private static func downscaleIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > maxDimension, maxSide > 0 else {
            return image
        }
        let ratio = maxDimension / maxSide
        let newSize = CGSize(
            width: (image.size.width * ratio).rounded(),
            height: (image.size.height * ratio).rounded()
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    private static func saveJPEG(_ image: UIImage, to url: URL, quality: CGFloat) -> Bool {
        guard let data = image.jpegData(compressionQuality: quality) else {
            return false
        }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
