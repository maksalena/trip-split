import Foundation
import SplitCore

/// Cached, locale-aware currency formatting. NumberFormatter creation is expensive, so reuse instances.
@MainActor
enum MoneyFormatter {
    private static var cache: [String: NumberFormatter] = [:]

    static func string(_ amount: Decimal, _ currency: Currency, showPlusSign: Bool = false) -> String {
        let text = formatter(for: currency).string(from: NSDecimalNumber(decimal: amount)) ?? "\(amount) \(currency.code)"
        return showPlusSign && amount > 0 ? "+" + text : text
    }

    /// Plain number for text fields, e.g. "12.5" -> "12.50" in the user's locale without the symbol.
    static func plain(_ amount: Decimal, _ currency: Currency) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = max(currency.fractionDigits, 2)
        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? "\(amount)"
    }

    private static func formatter(for currency: Currency) -> NumberFormatter {
        if let cached = cache[currency.code] { return cached }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency.code
        formatter.maximumFractionDigits = currency.fractionDigits
        formatter.minimumFractionDigits = currency.fractionDigits
        cache[currency.code] = formatter
        return formatter
    }
}
