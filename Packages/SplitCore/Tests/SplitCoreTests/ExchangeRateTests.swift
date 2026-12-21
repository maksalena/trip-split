import Foundation
import Testing
@testable import SplitCore

/// Thread-safe mock provider that counts calls and can be switched offline.
final class MockRateProvider: ExchangeRateProviding, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls = 0
    private var _rate: Decimal
    private var _offline = false
    let delay: UInt64

    init(rate: Decimal, delayNanoseconds: UInt64 = 0) {
        _rate = rate
        delay = delayNanoseconds
    }

    var calls: Int { lock.withLock { _calls } }
    func set(rate: Decimal) { lock.withLock { _rate = rate } }
    func set(offline: Bool) { lock.withLock { _offline = offline } }

    func fetchRate(from: Currency, to: Currency) async throws -> ExchangeRate {
        let (rate, offline) = lock.withLock { () -> (Decimal, Bool) in
            _calls += 1
            return (_rate, _offline)
        }
        if delay > 0 { try await Task.sleep(nanoseconds: delay) }
        if offline { throw URLError(.notConnectedToInternet) }
        return ExchangeRate(from: from, to: to, rate: rate, rateDate: Date(timeIntervalSince1970: 0), fetchedAt: Date())
    }
}

/// Mutable clock for TTL tests.
final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_000_000)
    var now: Date { lock.withLock { current } }
    func advance(_ seconds: TimeInterval) { lock.withLock { current += seconds } }
}

@Suite("Exchange rates")
struct ExchangeRateTests {
    let usd = Currency.usDollar, eur = Currency.euro

    @Test func sameCurrencyNeedsNoNetwork() async throws {
        let provider = MockRateProvider(rate: 2)
        let service = ExchangeRateService(provider: provider, cacheURL: nil)
        #expect(try await service.quote(from: eur, to: eur).rate.rate == 1)
        #expect(provider.calls == 0)
    }

    @Test func freshCacheIsReusedAndExpires() async throws {
        let provider = MockRateProvider(rate: Decimal(string: "0.9")!)
        let clock = TestClock()
        let service = ExchangeRateService(provider: provider, cacheURL: nil, timeToLive: 60, now: { clock.now })
        _ = try await service.quote(from: usd, to: eur)
        _ = try await service.quote(from: usd, to: eur)
        #expect(provider.calls == 1)
        clock.advance(61)
        provider.set(rate: Decimal(string: "0.95")!)
        #expect(try await service.quote(from: usd, to: eur).rate.rate == Decimal(string: "0.95"))
        #expect(provider.calls == 2)
        _ = try await service.quote(from: usd, to: eur, forceRefresh: true)
        #expect(provider.calls == 3)
    }

    @Test func offlineFallsBackToStaleCache() async throws {
        let provider = MockRateProvider(rate: Decimal(string: "0.9")!)
        let clock = TestClock()
        let service = ExchangeRateService(provider: provider, cacheURL: nil, timeToLive: 60, now: { clock.now })
        _ = try await service.quote(from: usd, to: eur)
        clock.advance(3600)
        provider.set(offline: true)
        let quote = try await service.quote(from: usd, to: eur)
        #expect(quote.isStale)
        #expect(quote.rate.rate == Decimal(string: "0.9"))
        await #expect(throws: URLError.self) { try await service.quote(from: eur, to: usd) }
    }

    @Test func concurrentRequestsAreCoalesced() async throws {
        let provider = MockRateProvider(rate: 1, delayNanoseconds: 100_000_000)
        let service = ExchangeRateService(provider: provider, cacheURL: nil)
        try await withThrowingTaskGroup(of: RateQuote.self) { group in
            for _ in 0..<10 { group.addTask { try await service.quote(from: usd, to: eur) } }
            for try await _ in group {}
        }
        #expect(provider.calls == 1)
    }

    @Test func diskCacheSurvivesRelaunch() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rates-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let online = MockRateProvider(rate: Decimal(string: "1.1")!)
        _ = try await ExchangeRateService(provider: online, cacheURL: url).quote(from: eur, to: usd)
        let offline = MockRateProvider(rate: 0)
        offline.set(offline: true)
        let relaunched = ExchangeRateService(provider: offline, cacheURL: url)
        #expect(await relaunched.cachedRate(from: eur, to: usd)?.rate == Decimal(string: "1.1"))
        #expect(try await relaunched.quote(from: eur, to: usd).rate.rate == Decimal(string: "1.1"))
    }
}

// MARK: - HTTP client (URLProtocol stub, no real network)

final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let (status, data) = Self.handler?(request) ?? (500, Data())
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@Suite("Frankfurter client", .serialized)
struct FrankfurterClientTests {
    private func makeClient() -> FrankfurterClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return FrankfurterClient(session: URLSession(configuration: config))
    }

    @Test func parsesRateAndBuildsQuery() async throws {
        var requestedURL: URL?
        StubURLProtocol.handler = { request in
            requestedURL = request.url
            return (200, Data(#"{"amount":1.0,"base":"USD","date":"2026-12-11","rates":{"EUR":0.92421}}"#.utf8))
        }
        let rate = try await makeClient().fetchRate(from: .usDollar, to: .euro)
        #expect(rate.rate == Decimal(string: "0.92421"))
        #expect(requestedURL?.absoluteString.contains("base=USD") == true)
        #expect(requestedURL?.absoluteString.contains("symbols=EUR") == true)
        let components = Calendar(identifier: .gregorian).dateComponents(in: TimeZone(identifier: "UTC")!, from: rate.rateDate)
        #expect(components.year == 2026 && components.month == 12 && components.day == 11)
    }

    @Test func mapsErrors() async {
        StubURLProtocol.handler = { _ in (404, Data()) }
        await #expect(throws: ExchangeRateError.rateUnavailable) { try await makeClient().fetchRate(from: .usDollar, to: .euro) }
        StubURLProtocol.handler = { _ in (200, Data(#"{"amount":1,"base":"USD","date":"2026-12-11","rates":{}}"#.utf8)) }
        await #expect(throws: ExchangeRateError.rateUnavailable) { try await makeClient().fetchRate(from: .usDollar, to: .euro) }
        StubURLProtocol.handler = { _ in (500, Data()) }
        await #expect(throws: ExchangeRateError.invalidResponse) { try await makeClient().fetchRate(from: .usDollar, to: .euro) }
    }
}

/// Hits the real API. Opt-in: `LIVE_RATES=1 swift test --filter LiveRates`.
@Suite("LiveRates", .enabled(if: ProcessInfo.processInfo.environment["LIVE_RATES"] == "1"))
struct LiveRatesTests {
    @Test func fetchesRealRate() async throws {
        let rate = try await FrankfurterClient().fetchRate(from: .usDollar, to: .euro)
        #expect(rate.rate > Decimal(string: "0.5")! && rate.rate < 2)
    }
}
