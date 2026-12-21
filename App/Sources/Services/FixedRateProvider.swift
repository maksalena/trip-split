import Foundation
import SplitCore

/// Deterministic rates for UI tests and screenshots — no network involved.
struct FixedRateProvider: ExchangeRateProviding {
    /// Units of EUR per 1 unit of currency.
    private static let eurValue: [String: Decimal] = ["EUR": 1, "USD": Decimal(string: "0.92")!, "GBP": Decimal(string: "1.17")!,
                                                      "CHF": Decimal(string: "1.07")!, "JPY": Decimal(string: "0.0062")!]

    func fetchRate(from: Currency, to: Currency) async throws -> ExchangeRate {
        guard let fromValue = Self.eurValue[from.code], let toValue = Self.eurValue[to.code] else {
            throw ExchangeRateError.rateUnavailable
        }
        let date = Date(timeIntervalSince1970: 1_796_947_200) // 2026-12-11
        return ExchangeRate(from: from, to: to, rate: (fromValue / toValue).rounded(scale: 6), rateDate: date, fetchedAt: date)
    }
}
