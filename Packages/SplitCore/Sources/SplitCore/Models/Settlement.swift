import Foundation

/// A recorded repayment between two participants, in the trip base currency.
public struct Settlement: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public var fromID: UUID
    public var toID: UUID
    public var amount: Decimal
    public var date: Date

    public init(id: UUID = UUID(), fromID: UUID, toID: UUID, amount: Decimal, date: Date = Date()) {
        self.id = id
        self.fromID = fromID
        self.toID = toID
        self.amount = amount
        self.date = date
    }
}
