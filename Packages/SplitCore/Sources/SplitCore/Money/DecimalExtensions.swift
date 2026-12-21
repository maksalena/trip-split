import Foundation

public extension Decimal {
    /// Rounds using banker-safe "plain" (half away from zero) rounding to `scale` fraction digits.
    func rounded(scale: Int, mode: NSDecimalNumber.RoundingMode = .plain) -> Decimal {
        var source = self
        var result = Decimal()
        NSDecimalRound(&result, &source, scale, mode)
        return result
    }

    var isNegative: Bool { self < 0 }

    var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }

    /// Parses user input like "12,50" or "12.50" independent of locale.
    init?(userInput: String, locale: Locale = .current) {
        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.replacingOccurrences(of: ",", with: ".")
        let allowed = CharacterSet(charactersIn: "0123456789.-")
        guard normalized.unicodeScalars.allSatisfy(allowed.contains),
              normalized.filter({ $0 == "." }).count <= 1,
              let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        self = value
    }
}
