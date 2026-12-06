import CryptoKit
import Foundation

struct WeatherSnapshot: Codable, Equatable {
    let temperatureC: Double
    let apparentTempC: Double
    let weatherCode: Int
    let isDay: Bool
    let cityName: String
    let fetchedAt: Date

    var formattedTemp: String {
        let rounded = Int(temperatureC.rounded())
        if rounded > 0 {
            return "+\(rounded)°"
        }
        return "\(rounded)°"
    }

    var sfSymbolName: String {
        switch weatherCode {
        case 0:
            return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2:
            return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3:
            return "cloud.fill"
        case 45, 48:
            return "cloud.fog.fill"
        case 51...57:
            return "cloud.drizzle.fill"
        case 61...67, 80...82:
            return "cloud.rain.fill"
        case 71...77, 85...86:
            return "cloud.snow.fill"
        case 95...99:
            return "cloud.bolt.rain.fill"
        default:
            return "cloud.fill"
        }
    }

    var shortConditionRU: String {
        switch weatherCode {
        case 0: return "Ясно"
        case 1, 2: return "Перем. облачно"
        case 3: return "Облачно"
        case 45, 48: return "Туман"
        case 51...57: return "Морось"
        case 61...67, 80...82: return "Дождь"
        case 71...77, 85...86: return "Снег"
        case 95...99: return "Гроза"
        default: return "Облачно"
        }
    }
}

enum WeatherService {
    private struct GeoLocation: Codable {
        let name: String
        let latitude: Double
        let longitude: Double
    }

    private struct GeocodingResponse: Decodable {
        struct Result: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
        }
        let results: [Result]?
    }

    private struct ForecastResponse: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let apparent_temperature: Double?
            let weather_code: Int
            let is_day: Int?
        }
        let current: Current
    }

    private static let cacheTTL: TimeInterval = 30 * 60

    static func loadOrFetch(city: String) async -> WeatherSnapshot? {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let key = sha256Hex(trimmed.lowercased())
        let cacheDir = weatherCacheDirectory()
        let weatherURL = cacheDir.appendingPathComponent("weather_\(key).json")
        let geoURL = cacheDir.appendingPathComponent("geo_\(key).json")

        let staleSnapshot = loadJSON(WeatherSnapshot.self, from: weatherURL)
        if let staleSnapshot, Date().timeIntervalSince(staleSnapshot.fetchedAt) < cacheTTL {
            return staleSnapshot
        }

        let geo: GeoLocation
        if let cachedGeo = loadJSON(GeoLocation.self, from: geoURL) {
            geo = cachedGeo
        } else if let fetchedGeo = await fetchGeocoding(for: trimmed) {
            saveJSON(fetchedGeo, to: geoURL)
            geo = fetchedGeo
        } else {
            return staleSnapshot
        }

        if let fresh = await fetchForecast(for: geo) {
            saveJSON(fresh, to: weatherURL)
            return fresh
        }

        return staleSnapshot
    }

    private static func fetchGeocoding(for city: String) async -> GeoLocation? {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: city),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "ru"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components?.url else { return nil }

        guard let data = await fetchData(from: url),
              let decoded = try? JSONDecoder().decode(GeocodingResponse.self, from: data),
              let first = decoded.results?.first else {
            return nil
        }

        return GeoLocation(name: first.name, latitude: first.latitude, longitude: first.longitude)
    }

    private static func fetchForecast(for geo: GeoLocation) async -> WeatherSnapshot? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(geo.latitude)),
            URLQueryItem(name: "longitude", value: String(geo.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else { return nil }

        guard let data = await fetchData(from: url),
              let decoded = try? JSONDecoder().decode(ForecastResponse.self, from: data) else {
            return nil
        }

        return WeatherSnapshot(
            temperatureC: decoded.current.temperature_2m,
            apparentTempC: decoded.current.apparent_temperature ?? decoded.current.temperature_2m,
            weatherCode: decoded.current.weather_code,
            isDay: (decoded.current.is_day ?? 1) == 1,
            cityName: geo.name,
            fetchedAt: Date()
        )
    }

    private static func fetchData(from url: URL) async -> Data? {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 8
        let session = URLSession(configuration: config)

        do {
            let (data, response) = try await session.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }

    private static func weatherCacheDirectory() -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("CarbonClockWeatherCache", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private static func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func loadJSON<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(T.self, from: data)
    }

    private static func saveJSON<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
