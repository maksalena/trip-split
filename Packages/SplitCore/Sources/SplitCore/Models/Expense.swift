import Foundation

public struct Expense: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var title: String
    /// Amount in the expense's own `currency`.
    public var amount: Decimal
    public var currency: Currency
    /// Multiplier converting `currency` into the trip's base currency (1 when equal).
    public var exchangeRate: Decimal
    public var payerID: UUID
    public var split: Split
    public var category: ExpenseCategory
    public var date: Date
    public var note: String

    public init(
        id: UUID = UUID(),
        title: String,
        amount: Decimal,
        currency: Currency,
        exchangeRate: Decimal = 1,
        payerID: UUID,
        split: Split,
        category: ExpenseCategory = .other,
        date: Date = Date(),
        note: String = ""
    ) {
        self.id = id
        self.title = title
        self.amount = amount
        self.currency = currency
        self.exchangeRate = exchangeRate
        self.payerID = payerID
        self.split = split
        self.category = category
        self.date = date
        self.note = note
    }

    /// Amount converted to the trip base currency, rounded to its minor units.
    public func baseAmount(in base: Currency) -> Decimal {
        guard currency != base else { return amount }
        return (amount * exchangeRate).rounded(scale: base.fractionDigits)
    }

    public func involves(_ participantID: UUID) -> Bool {
        payerID == participantID || split.participantIDs.contains(participantID)
    }
}
