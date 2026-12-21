import Foundation
import Testing
@testable import SplitCore

@Suite("Balances & settlement")
struct BalanceTests {
    let anna = Fixtures.anna, ben = Fixtures.ben, chris = Fixtures.chris, dana = Fixtures.dana

    @Test func balancesFromExpenses() {
        let trip = Fixtures.trip(expenses: [
            Fixtures.equalExpense(90, paidBy: anna, among: [anna, ben, chris]),
            Fixtures.equalExpense(30, paidBy: ben, among: [ben, chris])
        ])
        let nets = Dictionary(uniqueKeysWithValues: BalanceCalculator.balances(for: trip).map { ($0.participantID, $0.net) })
        #expect(nets[anna.id] == 60)
        #expect(nets[ben.id] == -15)
        #expect(nets[chris.id] == -45)
    }

    @Test func suggestedTransfersSettleEverything() {
        var trip = Fixtures.trip(expenses: [
            Fixtures.equalExpense(90, paidBy: anna, among: [anna, ben, chris]),
            Fixtures.equalExpense(30, paidBy: ben, among: [ben, chris])
        ])
        let transfers = BalanceCalculator.suggestedTransfers(for: trip)
        #expect(transfers == [Transfer(fromID: chris.id, toID: anna.id, amount: 45),
                              Transfer(fromID: ben.id, toID: anna.id, amount: 15)])
        trip.settlements = transfers.map { Settlement(fromID: $0.fromID, toID: $0.toID, amount: $0.amount) }
        #expect(BalanceCalculator.isSettled(trip))
        #expect(BalanceCalculator.suggestedTransfers(for: trip).isEmpty)
    }

    @Test func partialSettlementReducesDebt() {
        let trip = Fixtures.trip(
            participants: [anna, ben],
            expenses: [Fixtures.equalExpense(100, paidBy: anna, among: [anna, ben])],
            settlements: [Settlement(fromID: ben.id, toID: anna.id, amount: 20)]
        )
        #expect(BalanceCalculator.suggestedTransfers(for: trip) == [Transfer(fromID: ben.id, toID: anna.id, amount: 30)])
    }

    @Test func emptyTripIsSettled() {
        #expect(BalanceCalculator.isSettled(Fixtures.trip()))
        #expect(BalanceCalculator.balances(for: Fixtures.trip()).allSatisfy { $0.net == 0 })
    }

    /// Property: balances always sum to zero and applying the suggested transfers settles the trip
    /// using at most n-1 payments.
    @Test func randomTripsAlwaysSettle() {
        var rng = SeededGenerator(seed: 7)
        let people = [anna, ben, chris, dana]
        for _ in 0..<300 {
            var trip = Fixtures.trip(participants: people)
            for _ in 0..<Int.random(in: 1...12, using: &rng) {
                let among = people.filter { _ in Bool.random(using: &rng) }
                guard !among.isEmpty else { continue }
                let amount = Decimal(Int.random(in: 1...50_000, using: &rng)) / 100
                let foreign = Bool.random(using: &rng)
                trip.expenses.append(Fixtures.equalExpense(
                    amount, paidBy: people.randomElement(using: &rng)!, among: among,
                    currency: foreign ? .usDollar : .euro, rate: foreign ? Decimal(string: "0.87")! : 1))
            }
            let sum = BalanceCalculator.balances(for: trip).reduce(Decimal(0)) { $0 + $1.net }
            #expect(sum == 0)
            let transfers = BalanceCalculator.suggestedTransfers(for: trip)
            #expect(transfers.count <= people.count - 1)
            trip.settlements = transfers.map { Settlement(fromID: $0.fromID, toID: $0.toID, amount: $0.amount) }
            #expect(BalanceCalculator.isSettled(trip))
        }
    }
}
