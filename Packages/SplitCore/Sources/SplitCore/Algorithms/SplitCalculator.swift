import Foundation

public enum SplitError: Error, Equatable, Sendable {
    case nonPositiveAmount
    case noParticipants
    case negativeValue
    case exactSumMismatch(expected: Decimal, actual: Decimal)
    case percentageSumMismatch(actual: Decimal)
}

/// Divides money between participants without ever losing or inventing a cent.
public enum SplitCalculator {
    /// Returns each participant's share of `total` (in `currency`) according to `split`.
    /// The returned shares always sum to `total` exactly (after rounding `total` to minor units).
    public static func shares(of total: Decimal, split: Split, currency: Currency) throws -> [UUID: Decimal] {
        let scale = currency.fractionDigits
        let total = total.rounded(scale: scale)
        try validateInput(total: total, split: split)

        switch split.method {
        case .equal:
            return distribute(total, weights: split.entries.map { ($0.participantID, Decimal(1)) }, scale: scale)
        case .shares:
            let weighted = split.entries.filter { $0.value > 0 }
            guard !weighted.isEmpty else { throw SplitError.noParticipants }
            return distribute(total, weights: weighted.map { ($0.participantID, $0.value) }, scale: scale)
        case .percentage:
            let sum = split.entries.reduce(Decimal(0)) { $0 + $1.value }.rounded(scale: 4)
            guard sum == 100 else { throw SplitError.percentageSumMismatch(actual: sum) }
            let weighted = split.entries.filter { $0.value > 0 }
            return distribute(total, weights: weighted.map { ($0.participantID, $0.value) }, scale: scale)
        case .exact:
            return try exactShares(total: total, split: split, scale: scale)
        }
    }

    private static func validateInput(total: Decimal, split: Split) throws {
        guard total > 0 else { throw SplitError.nonPositiveAmount }
        guard !split.entries.isEmpty else { throw SplitError.noParticipants }
        guard !split.entries.contains(where: { $0.value < 0 }) else { throw SplitError.negativeValue }
    }

    private static func exactShares(total: Decimal, split: Split, scale: Int) throws -> [UUID: Decimal] {
        let amounts = split.entries.map { ($0.participantID, $0.value.rounded(scale: scale)) }
        let sum = amounts.reduce(Decimal(0)) { $0 + $1.1 }
        guard sum == total else { throw SplitError.exactSumMismatch(expected: total, actual: sum) }
        var result: [UUID: Decimal] = [:]
        for (id, amount) in amounts where amount > 0 { result[id, default: 0] += amount }
        guard !result.isEmpty else { throw SplitError.noParticipants }
        return result
    }

    private struct Portion {
        let id: UUID
        var amount: Decimal
        let remainder: Decimal
        let order: Int
    }

    /// Validates a split without needing the result.
    public static func validate(total: Decimal, split: Split, currency: Currency) -> SplitError? {
        do {
            _ = try shares(of: total, split: split, currency: currency)
            return nil
        } catch let error as SplitError {
            return error
        } catch {
            return .noParticipants
        }
    }

    /// Largest-remainder (Hamilton) apportionment: floor every share to minor units, then hand the
    /// leftover units to the entries with the biggest fractional parts (ties: original order).
    public static func distribute(_ total: Decimal, weights: [(UUID, Decimal)], scale: Int) -> [UUID: Decimal] {
        let weightSum = weights.reduce(Decimal(0)) { $0 + $1.1 }
        guard weightSum > 0 else { return [:] }
        var unit = Decimal(1)
        for _ in 0..<scale { unit /= 10 }

        var floored: [Portion] = []
        for (order, (id, weight)) in weights.enumerated() {
            let exact = total * weight / weightSum
            let down = exact.rounded(scale: scale, mode: .down)
            floored.append(Portion(id: id, amount: down, remainder: exact - down, order: order))
        }
        var leftover = total - floored.reduce(Decimal(0)) { $0 + $1.amount }
        let byRemainder = floored.indices.sorted {
            floored[$0].remainder == floored[$1].remainder
                ? floored[$0].order < floored[$1].order
                : floored[$0].remainder > floored[$1].remainder
        }
        var cursor = 0
        while leftover >= unit, !byRemainder.isEmpty {
            floored[byRemainder[cursor % byRemainder.count]].amount += unit
            leftover -= unit
            cursor += 1
        }
        var result: [UUID: Decimal] = [:]
        for entry in floored { result[entry.id, default: 0] += entry.amount }
        return result
    }
}

public extension Expense {
    /// Shares converted to the trip base currency. Sums exactly to `baseAmount(in:)`.
    func baseShares(in base: Currency) throws -> [UUID: Decimal] {
        let local = try SplitCalculator.shares(of: amount, split: split, currency: currency)
        guard currency != base else { return local }
        // Re-apportion the converted total proportionally to local shares so rounding stays exact.
        let ordered = split.participantIDs.reduce(into: [UUID]()) { if !$0.contains($1) { $0.append($1) } }
            .compactMap { id in local[id].map { (id, $0) } }
        return SplitCalculator.distribute(baseAmount(in: base), weights: ordered, scale: base.fractionDigits)
    }
}
