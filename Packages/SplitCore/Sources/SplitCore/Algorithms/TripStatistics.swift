import Foundation

/// Aggregates for the statistics screen. All amounts are in the trip base currency.
public struct TripStatistics: Sendable {
    public struct Slice<Key: Hashable & Sendable>: Hashable, Sendable {
        public let key: Key
        public let amount: Decimal
        /// Fraction of the total, 0...1.
        public let fraction: Double
    }

    public let total: Decimal
    public let byCategory: [Slice<ExpenseCategory>]
    /// Each person's share of the spending (what they consumed, not what they paid).
    public let byParticipant: [Slice<UUID>]
    /// One entry per calendar day from the first to the last expense, including empty days.
    public let byDay: [Slice<Date>]
    public let dailyAverage: Decimal

    public init(trip: Trip, calendar: Calendar = .current) {
        let base = trip.baseCurrency
        total = trip.totalSpent

        var categories: [ExpenseCategory: Decimal] = [:]
        var people: [UUID: Decimal] = [:]
        var days: [Date: Decimal] = [:]
        for expense in trip.expenses {
            let amount = expense.baseAmount(in: base)
            categories[expense.category, default: 0] += amount
            days[calendar.startOfDay(for: expense.date), default: 0] += amount
            for (id, share) in (try? expense.baseShares(in: base)) ?? [:] { people[id, default: 0] += share }
        }
        let total = total
        func slice<Key>(_ key: Key, _ amount: Decimal) -> Slice<Key> {
            Slice(key: key, amount: amount, fraction: total > 0 ? (amount / total).doubleValue : 0)
        }
        byCategory = categories.filter { $0.value > 0 }
            .sorted { $0.value == $1.value ? $0.key.rawValue < $1.key.rawValue : $0.value > $1.value }
            .map { slice($0.key, $0.value) }
        let order = Dictionary(uniqueKeysWithValues: trip.participants.enumerated().map { ($1.id, $0) })
        byParticipant = trip.participants.map { slice($0.id, people[$0.id] ?? 0) }
            .sorted { $0.amount == $1.amount ? order[$0.key, default: 0] < order[$1.key, default: 0] : $0.amount > $1.amount }

        if let first = days.keys.min(), let last = days.keys.max() {
            var filled: [Slice<Date>] = []
            var day = first
            while day <= last {
                filled.append(slice(day, days[day] ?? 0))
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
            byDay = filled
            dailyAverage = (total / Decimal(filled.count)).rounded(scale: base.fractionDigits)
        } else {
            byDay = []
            dailyAverage = 0
        }
    }
}
