import Foundation

public struct Trip: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var name: String
    public var emoji: String
    public var baseCurrency: Currency
    public var participants: [Participant]
    public var expenses: [Expense]
    public var settlements: [Settlement]
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "✈️",
        baseCurrency: Currency,
        participants: [Participant] = [],
        expenses: [Expense] = [],
        settlements: [Settlement] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.baseCurrency = baseCurrency
        self.participants = participants
        self.expenses = expenses
        self.settlements = settlements
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func participant(_ id: UUID) -> Participant? {
        participants.first { $0.id == id }
    }

    /// Total spent, in base currency (settlements are transfers, not spending).
    public var totalSpent: Decimal {
        expenses.reduce(Decimal(0)) { $0 + $1.baseAmount(in: baseCurrency) }
    }

    /// A participant can be removed only if no expense or settlement references them.
    public func canRemoveParticipant(_ id: UUID) -> Bool {
        !expenses.contains { $0.involves(id) } && !settlements.contains { $0.fromID == id || $0.toID == id }
    }

    public var sortedExpenses: [Expense] {
        expenses.sorted { $0.date == $1.date ? $0.title < $1.title : $0.date > $1.date }
    }
}
