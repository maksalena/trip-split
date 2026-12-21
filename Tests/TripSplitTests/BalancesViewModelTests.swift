import Foundation
import SplitCore
import Testing
@testable import TripSplit

@MainActor
@Suite("Balances")
struct BalancesViewModelTests {
    let anna = Participant(name: "Anna")
    let ben = Participant(name: "Ben")
    let chris = Participant(name: "Chris")

    private func makeViewModel() -> (BalancesViewModel, TripStore, Trip) {
        let trip = Trip(name: "Rome", emoji: "🍝", baseCurrency: .euro, participants: [anna, ben, chris], expenses: [
            Expense(title: "Hotel", amount: 90, currency: .euro, payerID: anna.id, split: .equal([anna.id, ben.id, chris.id]))
        ])
        let store = TripStore(repository: InMemoryTripRepository())
        store.add(trip)
        return (BalancesViewModel(tripID: trip.id, store: store, now: { Date(timeIntervalSince1970: 0) }), store, trip)
    }

    @Test func balancesAndTransfers() {
        let (viewModel, _, _) = makeViewModel()
        #expect(viewModel.balances.map(\.state) == [.owed, .owes, .owes])
        #expect(viewModel.balances.map(\.colorIndex) == [0, 1, 2])
        #expect(viewModel.balances[0].net.hasPrefix("+"))
        #expect(viewModel.transfers.count == 2)
        #expect(viewModel.transfers.allSatisfy { $0.to == anna && $0.amount == 30 })
        #expect(viewModel.payments.isEmpty)
    }

    @Test func fullAndPartialPayments() {
        let (viewModel, store, trip) = makeViewModel()
        #expect(viewModel.recordPayment(from: ben.id, to: anna.id, amount: 30))
        #expect(viewModel.recordPayment(from: chris.id, to: anna.id, amount: 10))
        #expect(viewModel.transfers == [TransferRow(from: chris, to: anna, fromColorIndex: 2, toColorIndex: 0,
                                                    amount: 20, amountText: MoneyFormatter.string(20, .euro))])
        #expect(viewModel.payments.count == 2)
        #expect(viewModel.balances[1].state == .settled)
        #expect(store.trip(id: trip.id)?.settlements.count == 2)
    }

    @Test func rejectsInvalidPayments() {
        let (viewModel, _, _) = makeViewModel()
        #expect(!viewModel.recordPayment(from: ben.id, to: anna.id, amount: 0))
        #expect(!viewModel.recordPayment(from: ben.id, to: ben.id, amount: 5))
        #expect(!viewModel.recordPayment(from: ben.id, to: anna.id, amount: Decimal(string: "0.001")!))
        #expect(viewModel.payments.isEmpty)
    }

    @Test func undoPaymentRestoresDebt() {
        let (viewModel, _, _) = makeViewModel()
        viewModel.recordPayment(from: ben.id, to: anna.id, amount: 30)
        #expect(viewModel.transfers.count == 1)
        viewModel.deletePayment(viewModel.payments[0].id)
        #expect(viewModel.transfers.count == 2)
    }

    @Test func shareTextListsTransfersThenSettled() {
        let (viewModel, _, _) = makeViewModel()
        let text = viewModel.shareText()
        #expect(text.contains("🍝 Rome"))
        #expect(text.contains("Ben → Anna"))
        viewModel.recordPayment(from: ben.id, to: anna.id, amount: 30)
        viewModel.recordPayment(from: chris.id, to: anna.id, amount: 30)
        #expect(viewModel.transfers.isEmpty)
        #expect(viewModel.shareText().contains(L10n.tr("balances.allSettled")))
    }
}
