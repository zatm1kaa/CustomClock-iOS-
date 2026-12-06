import Foundation
import UIKit

enum AppGroupResolver {
    static let defaultGroupID = "group.com.carbonclock.app"

    private static var cachedResolution: (groupID: String?, containerURL: URL?)?

    static var resolvedGroupID: String? {
        resolveIfNeeded().groupID
    }

    static var sharedContainerURL: URL? {
        resolveIfNeeded().containerURL
    }

    static var sharedDefaults: UserDefaults {
        if let groupID = resolvedGroupID,
           let defaults = UserDefaults(suiteName: groupID) {
            return defaults
        }
        return .standard
    }

    static var isAppGroupAvailable: Bool {
        sharedContainerURL != nil
    }

    private static func resolveIfNeeded() -> (groupID: String?, containerURL: URL?) {
        if let cached = cachedResolution {
            return cached
        }

        var candidates: [String] = []
        if let provisionGroups = readProvisionedAppGroups() {
            candidates.append(contentsOf: provisionGroups)
        }
        candidates.append(defaultGroupID)

        if let bundleID = Bundle.main.bundleIdentifier {
            let baseID = bundleID.hasSuffix(".widget")
                ? String(bundleID.dropLast(".widget".count))
                : bundleID
            candidates.append("group.\(baseID)")
        }

        var seen = Set<String>()
        for candidate in candidates where seen.insert(candidate).inserted {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: candidate) {
                let result: (String?, URL?) = (candidate, url)
                cachedResolution = result
                return result
            }
        }

        let fallback: (String?, URL?) = (nil, nil)
        cachedResolution = fallback
        return fallback
    }

    /// Parses `embedded.mobileprovision` to discover App Group IDs rewritten by SideStore / Sideloadly / AltStore.
    private static func readProvisionedAppGroups() -> [String]? {
        guard let profilePath = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") else {
            return nil
        }

        do {
            let rawString = try String(contentsOfFile: profilePath, encoding: .isoLatin1)
            guard let startRange = rawString.range(of: "<plist"),
                  let endRange = rawString.range(of: "</plist>", range: startRange.lowerBound..<rawString.endIndex) else {
                return nil
            }

            let xmlString = String(rawString[startRange.lowerBound..<endRange.upperBound])
            guard let plistData = xmlString.data(using: .isoLatin1) else {
                return nil
            }

            let plistObject = try PropertyListSerialization.propertyList(from: plistData, options: [], format: nil)
            guard let dict = plistObject as? [String: Any],
                  let entitlements = dict["Entitlements"] as? [String: Any] else {
                return nil
            }

            if let groups = entitlements["com.apple.security.application-groups"] as? [String] {
                return groups
            } else if let singleGroup = entitlements["com.apple.security.application-groups"] as? String {
                return [singleGroup]
            }
        } catch {
            return nil
        }

        return nil
    }

    // MARK: - Image Storage Helpers

    private static var storageBaseURL: URL {
        if let container = sharedContainerURL {
            return container
        }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var originalWallpaperURL: URL {
        storageBaseURL.appendingPathComponent("original_wallpaper.jpg")
    }

    static func cropFileURL(for position: ClockSettings.WidgetPosition) -> URL {
        storageBaseURL.appendingPathComponent("crop_\(position.rawValue).jpg")
    }

    static func saveJPEG(_ image: UIImage, to url: URL, quality: CGFloat = 0.90) -> Bool {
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

    static func loadCroppedImage(for position: ClockSettings.WidgetPosition) -> UIImage? {
        let url = cropFileURL(for: position)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }

    static func loadOriginalWallpaper() -> UIImage? {
        let url = originalWallpaperURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }

    static var hasOriginalWallpaper: Bool {
        FileManager.default.fileExists(atPath: originalWallpaperURL.path)
    }
}
