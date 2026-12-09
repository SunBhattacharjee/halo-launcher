import Foundation

final class ExchangeRateService {
    enum Status: Equatable {
        case ready
        case loading
        case unavailable
    }

    struct Source {
        let url: URL
        let decode: (Data, Date) -> ExchangeRates?
    }

    static let refreshInterval: TimeInterval = 12 * 3600
    static let retryCooldown: TimeInterval = 300
    static let sources: [Source] = [
        Source(url: URL(string: "https://open.er-api.com/v6/latest/USD")!, decode: ExchangeRateDecoder.openExchangeRateAPI),
        Source(url: URL(string: "https://api.frankfurter.dev/v1/latest?base=USD")!, decode: ExchangeRateDecoder.frankfurter)
    ]
    private static let fileURL = AppPaths.support.appendingPathComponent("exchange-rates.json")

    var onUpdate: (() -> Void)?

    private let lock = NSLock()
    private var cached: ExchangeRates?
    private var isLoadingCache: Bool
    private var refreshDeferred = false
    private var isFetching = false
    private var lastFetchFailed = false
    private var lastAttemptAt = Date.distantPast
    private let ioQueue = DispatchQueue(label: "halo.currency.io", qos: .utility)
    private let session: URLSession

    init(loadCached: Bool = true) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 10
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config)
        isLoadingCache = loadCached

        guard loadCached else { return }
        let url = Self.fileURL
        ioQueue.async { [weak self] in
            let loaded = JSONFile.read(ExchangeRates.self, from: url)
            self?.finishLoadingCache(loaded)
        }
    }

    var rates: ExchangeRates? {
        lock.lock()
        defer { lock.unlock() }
        return cached
    }

    var status: Status {
        lock.lock()
        defer { lock.unlock() }
        if cached != nil { return .ready }
        return lastFetchFailed && !isFetching ? .unavailable : .loading
    }

    func refreshIfNeeded(now: Date = Date()) {
        lock.lock()
        if isLoadingCache {
            refreshDeferred = true
        }
        let shouldFetch = !isLoadingCache
            && !isFetching
            && now.timeIntervalSince(lastAttemptAt) >= Self.retryCooldown
            && (cached?.isStale(now: now, maxAge: Self.refreshInterval) ?? true)
        if shouldFetch {
            isFetching = true
            lastAttemptAt = now
        }
        lock.unlock()
        if shouldFetch {
            fetch(from: Self.sources[...])
        }
    }

    func retryNow() {
        lock.lock()
        if !isFetching {
            lastAttemptAt = .distantPast
        }
        lock.unlock()
        refreshIfNeeded()
    }

    private func finishLoadingCache(_ loaded: ExchangeRates?) {
        lock.lock()
        if cached == nil, let loaded {
            cached = loaded
        }
        isLoadingCache = false
        let deferred = refreshDeferred
        refreshDeferred = false
        lock.unlock()
        notify()
        if deferred {
            refreshIfNeeded()
        }
    }

    private func fetch(from sources: ArraySlice<Source>) {
        guard let source = sources.first else {
            finish(with: nil)
            return
        }
        session.dataTask(with: source.url) { [weak self] data, response, error in
            guard let self else { return }
            let ok = error == nil && ((response as? HTTPURLResponse).map { (200...299).contains($0.statusCode) } ?? false)
            if ok, let data, let rates = source.decode(data, Date()) {
                self.finish(with: rates)
            } else {
                self.fetch(from: sources.dropFirst())
            }
        }.resume()
    }

    private func finish(with rates: ExchangeRates?) {
        lock.lock()
        isFetching = false
        lastFetchFailed = rates == nil
        if let rates {
            cached = rates
        }
        lock.unlock()
        if let rates {
            JSONFile.write(rates, to: Self.fileURL, on: ioQueue)
        }
        notify()
    }

    private func notify() {
        DispatchQueue.main.async { [weak self] in
            self?.onUpdate?()
        }
    }
}
