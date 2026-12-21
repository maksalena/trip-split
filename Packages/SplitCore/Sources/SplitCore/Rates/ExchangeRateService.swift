import Foundation

/// Caching layer over an `ExchangeRateProviding`:
/// - fresh cache hits never touch the network,
/// - concurrent requests for the same pair share one network call,
/// - when offline, an expired cached rate is returned and flagged as stale,
/// - the cache is persisted to disk so rates survive relaunches (useful when abroad without data).
public actor ExchangeRateService: ExchangeRateFetching {
    private let provider: ExchangeRateProviding
    private let cacheURL: URL?
    private let timeToLive: TimeInterval
    private let now: @Sendable () -> Date
    private var cache: [String: ExchangeRate] = [:]
    private var inFlight: [String: Task<ExchangeRate, Error>] = [:]
    private var didLoadDisk = false

    public init(provider: ExchangeRateProviding, cacheURL: URL?, timeToLive: TimeInterval = 6 * 60 * 60,
                now: @escaping @Sendable () -> Date = Date.init) {
        self.provider = provider
        self.cacheURL = cacheURL
        self.timeToLive = timeToLive
        self.now = now
    }

    public static func defaultCacheURL() -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("exchange-rates.json")
    }

    public func quote(from: Currency, to: Currency, forceRefresh: Bool = false) async throws -> RateQuote {
        if from == to {
            let date = now()
            return RateQuote(rate: ExchangeRate(from: from, to: to, rate: 1, rateDate: date, fetchedAt: date), isStale: false)
        }
        loadDiskCacheIfNeeded()
        let key = Self.key(from, to)
        if !forceRefresh, let cached = cache[key], now().timeIntervalSince(cached.fetchedAt) < timeToLive {
            return RateQuote(rate: cached, isStale: false)
        }
        do {
            let fetched = try await fetchCoalesced(key: key, from: from, to: to)
            // Expiry is measured with our own clock, never with a timestamp supplied by the provider.
            let rate = ExchangeRate(from: from, to: to, rate: fetched.rate, rateDate: fetched.rateDate, fetchedAt: now())
            cache[key] = rate
            persist()
            return RateQuote(rate: rate, isStale: false)
        } catch {
            if let cached = cache[key] { return RateQuote(rate: cached, isStale: true) }
            throw error
        }
    }

    /// Last known rate without any network access.
    public func cachedRate(from: Currency, to: Currency) -> ExchangeRate? {
        loadDiskCacheIfNeeded()
        return cache[Self.key(from, to)]
    }

    private func fetchCoalesced(key: String, from: Currency, to: Currency) async throws -> ExchangeRate {
        if let task = inFlight[key] { return try await task.value }
        let provider = provider
        let task = Task { try await provider.fetchRate(from: from, to: to) }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }

    private static func key(_ from: Currency, _ to: Currency) -> String { "\(from.code)-\(to.code)" }

    private func loadDiskCacheIfNeeded() {
        guard !didLoadDisk else { return }
        didLoadDisk = true
        guard let cacheURL, let data = try? Data(contentsOf: cacheURL),
              let stored = try? JSONDecoder().decode([String: ExchangeRate].self, from: data) else { return }
        cache.merge(stored) { current, _ in current }
    }

    private func persist() {
        guard let cacheURL, let data = try? JSONEncoder().encode(cache) else { return }
        try? data.write(to: cacheURL, options: .atomic)
    }
}
