import Foundation

/// ISO 4217 currency with knowledge of its minor units (e.g. JPY = 0, USD = 2).
public struct Currency: Hashable, Codable, Sendable, Identifiable, Comparable {
    public let code: String
    public var id: String { code }

    public init(code: String) {
        self.code = code.uppercased()
    }

    public var fractionDigits: Int {
        Currency.fractionDigitsCache[code] ?? Currency.computeFractionDigits(code)
    }

    /// Smallest representable unit, e.g. 0.01 for EUR.
    public var minorUnit: Decimal {
        var unit = Decimal(1)
        for _ in 0..<fractionDigits { unit /= 10 }
        return unit
    }

    public func localizedName(locale: Locale = .current) -> String {
        locale.localizedString(forCurrencyCode: code) ?? code
    }

    public static func < (lhs: Currency, rhs: Currency) -> Bool { lhs.code < rhs.code }

    // MARK: - Catalog

    /// Currencies supported by the free ECB-backed rates API plus common travel currencies.
    public static let supported: [Currency] = [
        "EUR", "USD", "GBP", "JPY", "CHF", "CAD", "AUD", "NZD", "CNY", "HKD", "SGD", "KRW",
        "INR", "IDR", "THB", "MYR", "PHP", "TRY", "SEK", "NOK", "DKK", "PLN", "CZK", "HUF",
        "RON", "BGN", "ISK", "ILS", "MXN", "BRL", "ZAR"
    ].map(Currency.init(code:))

    public static let euro = Currency(code: "EUR")
    public static let usDollar = Currency(code: "USD")

    private static let fractionDigitsCache: [String: Int] = ["JPY": 0, "KRW": 0, "ISK": 0, "HUF": 2, "IDR": 2]

    private static func computeFractionDigits(_ code: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        return formatter.maximumFractionDigits
    }
}
