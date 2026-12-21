import Foundation

public struct ExchangeRate: Codable, Sendable, Equatable {
    public let from: Currency
    public let to: Currency
    /// How many `to` units one `from` unit buys.
    public let rate: Decimal
    /// Publication date of the reference rate (ECB publishes on working days).
    public let rateDate: Date
    /// When this app fetched it — used for cache expiry.
    public let fetchedAt: Date

    public init(from: Currency, to: Currency, rate: Decimal, rateDate: Date, fetchedAt: Date) {
        self.from = from
        self.to = to
        self.rate = rate
        self.rateDate = rateDate
        self.fetchedAt = fetchedAt
    }
}

public struct RateQuote: Sendable, Equatable {
    public let rate: ExchangeRate
    /// True when the network failed and an expired cached rate was used instead.
    public let isStale: Bool

    public init(rate: ExchangeRate, isStale: Bool) {
        self.rate = rate
        self.isStale = isStale
    }
}

public enum ExchangeRateError: Error, Equatable {
    case invalidResponse
    case rateUnavailable
}

public protocol ExchangeRateProviding: Sendable {
    func fetchRate(from: Currency, to: Currency) async throws -> ExchangeRate
}

/// Abstraction used by the UI so it can be mocked in tests.
public protocol ExchangeRateFetching: Sendable {
    func quote(from: Currency, to: Currency, forceRefresh: Bool) async throws -> RateQuote
}
