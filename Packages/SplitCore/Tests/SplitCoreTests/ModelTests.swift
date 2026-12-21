import Foundation
import Testing
@testable import SplitCore

@Suite("Money & models")
struct ModelTests {
    @Test(arguments: [("12,50", Decimal(string: "12.5")), ("12.50", Decimal(string: "12.5")),
                      (" 1 000.1 ", Decimal(string: "1000.1")), ("0", Decimal(0))])
    func parsesUserInput(input: String, expected: Decimal?) {
        #expect(Decimal(userInput: input) == expected)
    }

    @Test(arguments: ["", "abc", "1.2.3", "12$"])
    func rejectsInvalidInput(input: String) {
        #expect(Decimal(userInput: input) == nil)
    }

    @Test func roundsToCurrencyScale() {
        #expect(Decimal(string: "10.005")!.rounded(scale: 2) == Decimal(string: "10.01"))
        #expect(Decimal(string: "10.004")!.rounded(scale: 2) == Decimal(string: "10"))
    }

    @Test func currencyFractionDigits() {
        #expect(Currency.euro.fractionDigits == 2)
        #expect(Currency(code: "JPY").fractionDigits == 0)
        #expect(Currency(code: "jpy").code == "JPY")
        #expect(Currency.euro.minorUnit == Decimal(string: "0.01"))
    }

    @Test func initials() {
        #expect(Fixtures.anna.initials == "AS")
        #expect(Fixtures.ben.initials == "B")
        #expect(Participant(name: "  ").initials == "?")
    }

    @Test func baseAmountConvertsAndRounds() {
        let expense = Fixtures.equalExpense(10, paidBy: Fixtures.anna, among: [Fixtures.anna],
                                            currency: .usDollar, rate: Decimal(string: "0.9234")!)
        #expect(expense.baseAmount(in: .euro) == Decimal(string: "9.23"))
        #expect(expense.baseAmount(in: .usDollar) == 10)
    }

    @Test func tripTotalsAndParticipantRemoval() {
        let expense = Fixtures.equalExpense(30, paidBy: Fixtures.anna, among: [Fixtures.anna, Fixtures.ben])
        let trip = Fixtures.trip(expenses: [expense])
        #expect(trip.totalSpent == 30)
        #expect(!trip.canRemoveParticipant(Fixtures.ben.id))
        #expect(trip.canRemoveParticipant(Fixtures.chris.id))
    }
}
