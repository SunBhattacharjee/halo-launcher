import Foundation

enum PlaceholderStyle: String, Codable, CaseIterable, Identifiable {
    case living
    case classic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .living: "Living (rotating lines)"
        case .classic: "Classic (“Halo Search”)"
        }
    }
}

enum PlaceholderCategory: String, Codable, CaseIterable, Identifiable {
    case greeting
    case wordOfTheDay
    case movieQuote
    case joke
    case quote
    case tip

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .greeting: "Greeting & morning weather"
        case .wordOfTheDay: "Word of the day"
        case .movieQuote: "Movie quotes"
        case .joke: "Jokes"
        case .quote: "Famous quotes"
        case .tip: "Halo tips"
        }
    }
}

struct WeatherLocation: Codable, Equatable {
    var query: String
    var displayName: String
    var latitude: Double
    var longitude: Double
}

enum TemperatureUnit: String, Codable, CaseIterable, Identifiable {
    case celsius
    case fahrenheit

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .celsius: "°C"
        case .fahrenheit: "°F"
        }
    }

    static var localeDefault: TemperatureUnit {
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
    }

    func format(celsius: Double) -> String {
        let value = self == .fahrenheit ? (celsius * 9.0 / 5.0 + 32.0) : celsius
        return "\(Int(value.rounded()))\(symbol)"
    }
}

struct WeatherSnapshot: Codable, Equatable {
    var temperatureCelsius: Double
    var weatherCode: Int
    var fetchedAt: Date
    var latitude: Double
    var longitude: Double
}

enum WeatherLookupError: LocalizedError, Equatable {
    case emptyQuery
    case notFound
    case networkFailed

    var errorDescription: String? {
        switch self {
        case .emptyQuery:
            "Enter a city name or postal code."
        case .notFound:
            "Couldn't find that city or postal code."
        case .networkFailed:
            "Couldn't reach Open-Meteo. Check your connection and try again."
        }
    }
}

final class WeatherService {
    static let refreshInterval: TimeInterval = 3 * 3600
    static let retryCooldown: TimeInterval = 600
    private static let fileURL = AppPaths.support.appendingPathComponent("weather.json")

    private let lock = NSLock()
    private var cachedSnapshot: WeatherSnapshot?
    private var isFetching = false
    private var forecastGeneration: UInt64 = 0
    private var forecastTask: URLSessionDataTask?
    private var lastAttemptAt = Date.distantPast
    private let ioQueue = DispatchQueue(label: "halo.weather.io", qos: .utility)
    private let session: URLSession

    init(loadCached: Bool = true) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 5
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config)

        if loadCached {
            let url = Self.fileURL
            ioQueue.async { [weak self] in
                guard let loaded = JSONFile.read(WeatherSnapshot.self, from: url) else { return }
                self?.storeSnapshotInMemory(loaded)
            }
        }
    }

    func currentReading(for location: WeatherLocation?, now: Date = Date()) -> WeatherSnapshot? {
        guard let location else { return nil }
        lock.lock()
        let snapshot = cachedSnapshot
        lock.unlock()
        return Self.isFresh(snapshot, for: location, now: now) ? snapshot : nil
    }

    func refreshInBackgroundIfNeeded(
        style: PlaceholderStyle,
        categories: [PlaceholderCategory],
        location: WeatherLocation?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        lock.lock()
        let snapshot = cachedSnapshot
        let busy = isFetching || now.timeIntervalSince(lastAttemptAt) < Self.retryCooldown
        guard !busy,
              Self.shouldFetch(
                  style: style,
                  categories: categories,
                  location: location,
                  snapshot: snapshot,
                  now: now,
                  calendar: calendar
              ),
              let location else {
            lock.unlock()
            return
        }
        isFetching = true
        forecastGeneration &+= 1
        let token = forecastGeneration
        lastAttemptAt = now
        lock.unlock()

        fetchForecast(for: location, generation: token)
    }

    func warmCache(for location: WeatherLocation) {
        lock.lock()
        forecastTask?.cancel()
        forecastTask = nil
        isFetching = true
        forecastGeneration &+= 1
        let token = forecastGeneration
        lastAttemptAt = Date()
        lock.unlock()

        fetchForecast(for: location, generation: token)
    }

    func lookupLocation(query: String, completion: @escaping (Result<WeatherLocation, WeatherLookupError>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(.emptyQuery))
            return
        }
        if let direct = Self.parseCoordinates(trimmed) {
            warmCache(for: direct)
            DispatchQueue.main.async {
                completion(.success(direct))
            }
            return
        }
        guard var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search") else {
            completion(.failure(.networkFailed))
            return
        }
        components.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "5"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else {
            completion(.failure(.networkFailed))
            return
        }

        session.dataTask(with: url) { [weak self] data, response, error in
            guard let self else { return }
            if error != nil {
                DispatchQueue.main.async { completion(.failure(.networkFailed)) }
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                DispatchQueue.main.async { completion(.failure(.networkFailed)) }
                return
            }
            if let data, let location = Self.decodeGeocoding(data, originalQuery: trimmed) {
                self.warmCache(for: location)
                DispatchQueue.main.async { completion(.success(location)) }
                return
            }
            // Fallback to OpenStreetMap Nominatim for global postal/PIN codes (e.g. Indian 6-digit PINs).
            self.lookupWithNominatim(query: trimmed, completion: completion)
        }.resume()
    }

    private func lookupWithNominatim(query: String, completion: @escaping (Result<WeatherLocation, WeatherLookupError>) -> Void) {
        guard var components = URLComponents(string: "https://nominatim.openstreetmap.org/search") else {
            DispatchQueue.main.async { completion(.failure(.notFound)) }
            return
        }
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "addressdetails", value: "1")
        ]
        guard let url = components.url else {
            DispatchQueue.main.async { completion(.failure(.notFound)) }
            return
        }

        var request = URLRequest(url: url)
        request.setValue("HaloLauncher/0.2 (https://github.com/SunBhattacharjee/halo-launcher)", forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")

        session.dataTask(with: request) { [weak self] data, response, error in
            let result: Result<WeatherLocation, WeatherLookupError>
            if error != nil {
                result = .failure(.networkFailed)
            } else if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                result = .failure(.notFound)
            } else if let data, let location = Self.decodeNominatim(data, originalQuery: query) {
                self?.warmCache(for: location)
                result = .success(location)
            } else {
                result = .failure(.notFound)
            }
            DispatchQueue.main.async {
                completion(result)
            }
        }.resume()
    }

    // MARK: - Pure Logic (Testable)

    static func isMorning(_ date: Date, calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return (5..<12).contains(hour)
    }

    static func isFresh(_ snapshot: WeatherSnapshot?, for location: WeatherLocation, now: Date) -> Bool {
        guard let snapshot else { return false }
        guard abs(snapshot.latitude - location.latitude) < 0.02,
              abs(snapshot.longitude - location.longitude) < 0.02 else {
            return false
        }
        let age = now.timeIntervalSince(snapshot.fetchedAt)
        return age >= -300 && age < refreshInterval
    }

    static func shouldFetch(
        style: PlaceholderStyle,
        categories: [PlaceholderCategory],
        location: WeatherLocation?,
        snapshot: WeatherSnapshot?,
        now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard style == .living,
              categories.contains(.greeting),
              let location,
              isMorning(now, calendar: calendar) else {
            return false
        }
        return !isFresh(snapshot, for: location, now: now)
    }

    static func conditionDescription(for code: Int) -> String {
        switch code {
        case 0: "clear"
        case 1, 2: "partly cloudy"
        case 3: "overcast"
        case 45, 48: "foggy"
        case 51, 53, 55, 56, 57: "drizzling"
        case 61, 63, 65, 66, 67, 80, 81, 82: "raining"
        case 71, 73, 75, 77, 85, 86: "snowing"
        case 95, 96, 99: "stormy"
        default: "mild"
        }
    }

    static func decodeForecast(_ data: Data, location: WeatherLocation, now: Date = Date()) -> WeatherSnapshot? {
        struct Response: Decodable {
            struct Current: Decodable {
                let temperature_2m: Double
                let weather_code: Int
            }
            let current: Current
        }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data) else { return nil }
        return WeatherSnapshot(
            temperatureCelsius: decoded.current.temperature_2m,
            weatherCode: decoded.current.weather_code,
            fetchedAt: now,
            latitude: location.latitude,
            longitude: location.longitude
        )
    }

    static func decodeGeocoding(_ data: Data, originalQuery: String) -> WeatherLocation? {
        struct Response: Decodable {
            struct Item: Decodable {
                let name: String
                let latitude: Double
                let longitude: Double
                let admin1: String?
                let country: String?
            }
            let results: [Item]?
        }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data),
              let first = decoded.results?.first else {
            return nil
        }
        var parts: [String] = []
        for candidate in [first.name, first.admin1, first.country] {
            guard let value = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty,
                  !parts.contains(where: { $0.caseInsensitiveCompare(value) == .orderedSame }) else {
                continue
            }
            parts.append(value)
        }
        return WeatherLocation(
            query: originalQuery,
            displayName: parts.isEmpty ? first.name : parts.joined(separator: ", "),
            latitude: first.latitude,
            longitude: first.longitude
        )
    }

    static func decodeNominatim(_ data: Data, originalQuery: String) -> WeatherLocation? {
        struct Item: Decodable {
            struct Address: Decodable {
                let city: String?
                let town: String?
                let village: String?
                let state_district: String?
                let municipality: String?
                let state: String?
                let country: String?
            }
            let lat: String
            let lon: String
            let display_name: String?
            let address: Address?
        }
        guard let items = try? JSONDecoder().decode([Item].self, from: data),
              let first = items.first,
              let lat = Double(first.lat),
              let lon = Double(first.lon) else {
            return nil
        }
        let place = first.address?.city
            ?? first.address?.town
            ?? first.address?.village
            ?? first.address?.state_district
            ?? first.address?.municipality
        var parts: [String] = []
        for candidate in [place, first.address?.state, first.address?.country] {
            guard let value = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty,
                  !parts.contains(where: { $0.caseInsensitiveCompare(value) == .orderedSame }) else {
                continue
            }
            parts.append(value)
        }
        let label = parts.isEmpty ? (first.display_name ?? originalQuery) : parts.joined(separator: ", ")
        return WeatherLocation(query: originalQuery, displayName: label, latitude: lat, longitude: lon)
    }

    static func parseCoordinates(_ text: String) -> WeatherLocation? {
        let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon) else {
            return nil
        }
        let formatted = String(format: "%.4f, %.4f", lat, lon)
        return WeatherLocation(query: text, displayName: formatted, latitude: lat, longitude: lon)
    }

    // MARK: - Private Network

    private func fetchForecast(for location: WeatherLocation, generation: UInt64) {
        guard var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast") else {
            finishFetch(nil, generation: generation)
            return
        }
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", location.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", location.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code")
        ]
        guard let url = components.url else {
            finishFetch(nil, generation: generation)
            return
        }

        let task = session.dataTask(with: url) { [weak self] data, response, error in
            guard error == nil,
                  (response as? HTTPURLResponse).map({ (200...299).contains($0.statusCode) }) ?? true,
                  let data,
                  let snapshot = Self.decodeForecast(data, location: location) else {
                self?.finishFetch(nil, generation: generation)
                return
            }
            self?.finishFetch(snapshot, generation: generation)
        }
        lock.lock()
        if forecastGeneration == generation {
            forecastTask = task
        }
        lock.unlock()
        task.resume()
    }

    private func finishFetch(_ snapshot: WeatherSnapshot?, generation: UInt64) {
        lock.lock()
        guard forecastGeneration == generation else {
            lock.unlock()
            return
        }
        isFetching = false
        forecastTask = nil
        if let snapshot {
            cachedSnapshot = snapshot
        }
        lock.unlock()

        if let snapshot {
            JSONFile.write(snapshot, to: Self.fileURL, on: ioQueue)
        }
    }

    private func storeSnapshotInMemory(_ snapshot: WeatherSnapshot) {
        lock.lock()
        if cachedSnapshot == nil {
            cachedSnapshot = snapshot
        }
        lock.unlock()
    }
}
