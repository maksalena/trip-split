import Foundation

/// Client for https://frankfurter.dev — free, keyless reference rates from the European Central Bank.
public struct FrankfurterClient: ExchangeRateProviding {
    private struct Response: Decodable {
        let base: String
        let date: String
        let rates: [String: Decimal]
    }

    private let session: URLSession
    private let baseURL: URL
    private let now: @Sendable () -> Date

    public init(session: URLSession = .shared,
                baseURL: URL = URL(string: "https://api.frankfurter.dev/v1")!,
                now: @escaping @Sendable () -> Date = Date.init) {
        self.session = session
        self.baseURL = baseURL
        self.now = now
    }

    public func fetchRate(from: Currency, to: Currency) async throws -> ExchangeRate {
        var components = URLComponents(url: baseURL.appendingPathComponent("latest"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "base", value: from.code), URLQueryItem(name: "symbols", value: to.code)]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ExchangeRateError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw http.statusCode == 404 || http.statusCode == 422 ? ExchangeRateError.rateUnavailable
                                                                    : ExchangeRateError.invalidResponse
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard let value = decoded.rates[to.code], value > 0 else { throw ExchangeRateError.rateUnavailable }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        // JSON numbers pass through Double; 6 decimals is the precision the ECB publishes.
        return ExchangeRate(from: from, to: to, rate: value.rounded(scale: 6),
                            rateDate: formatter.date(from: decoded.date) ?? now(), fetchedAt: now())
    }
}
