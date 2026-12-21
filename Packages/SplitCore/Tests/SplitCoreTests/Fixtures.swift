import Foundation
@testable import SplitCore

enum Fixtures {
    static let anna = Participant(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!, name: "Anna Smith")
    static let ben = Participant(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!, name: "Ben")
    static let chris = Participant(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000C")!, name: "Chris")
    static let dana = Participant(id: UUID(uuidString: "00000000-0000-0000-0000-00000000000D")!, name: "Dana")

    static func trip(
        currency: Currency = .euro,
        participants: [Participant] = [anna, ben, chris],
        expenses: [Expense] = [],
        settlements: [Settlement] = []
    ) -> Trip {
        Trip(name: "Lisbon", baseCurrency: currency, participants: participants,
             expenses: expenses, settlements: settlements)
    }

    static func equalExpense(
        _ amount: Decimal, paidBy payer: Participant, among people: [Participant],
        currency: Currency = .euro, rate: Decimal = 1
    ) -> Expense {
        Expense(title: "Dinner", amount: amount, currency: currency, exchangeRate: rate,
                payerID: payer.id, split: .equal(people.map(\.id)))
    }
}
