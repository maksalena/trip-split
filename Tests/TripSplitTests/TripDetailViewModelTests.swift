import Foundation
import SplitCore
import Testing
@testable import TripSplit

@MainActor
@Suite("Trip detail")
struct TripDetailViewModelTests {
    let anna = Participant(name: "Anna")
    let ben = Participant(name: "Ben")

    private func makeStore(_ trip: Trip) -> TripStore {
        let store = TripStore(repository: InMemoryTripRepository())
        store.add(trip)
        return store
    }

    @Test func groupsExpensesByDayNewestFirst() {
        let calendar = Calendar(identifier: .gregorian)
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = day1.addingTimeInterval(86_400 * 2)
        let trip = Trip(name: "T", baseCurrency: .euro, participants: [anna, ben], expenses: [
            Expense(title: "Old", amount: 10, currency: .euro, payerID: anna.id, split: .equal([anna.id, ben.id]), date: day1),
            Expense(title: "New", amount: 20, currency: .euro, payerID: ben.id, split: .equal([anna.id]), date: day2),
            Expense(title: "New 2", amount: 5, currency: .euro, payerID: ben.id, split: .equal([anna.id]), date: day2)
        ])
        let viewModel = TripDetailViewModel(tripID: trip.id, store: makeStore(trip), calendar: calendar)
        #expect(viewModel.sections.count == 2)
        #expect(viewModel.sections[0].rows.map(\.title) == ["New", "New 2"])
        #expect(viewModel.sections[1].rows.map(\.title) == ["Old"])
    }

    @Test func rowDescribesPayerSplitAndForeignAmount() {
        let trip = Trip(name: "T", baseCurrency: .euro, participants: [anna, ben], expenses: [])
        let foreign = Expense(title: "Surf", amount: 100, currency: .usDollar, exchangeRate: Decimal(string: "0.9")!,
                              payerID: anna.id, split: .equal([ben.id]))
        let row = TripDetailViewModel.makeRow(foreign, trip: trip)
        #expect(row.subtitle.contains("Anna"))
        #expect(row.subtitle.contains("Ben"))
        #expect(row.amount.contains("90"))
        #expect(row.originalAmount?.contains("100") == true)

        let local = Expense(title: "Taxi", amount: 10, currency: .euro, payerID: anna.id, split: .equal([anna.id, ben.id]))
        #expect(TripDetailViewModel.makeRow(local, trip: trip).originalAmount == nil)
    }

    @Test func summaryReflectsBalances() {
        var trip = Trip(name: "T", baseCurrency: .euro, participants: [anna, ben])
        #expect(TripDetailViewModel.makeSummary(trip).isSettled == false, "empty trip is not shown as settled")
        #expect(!TripDetailViewModel.makeSummary(trip).hasExpenses, "no balances button for an empty trip")
        trip.expenses = [Expense(title: "Taxi", amount: 30, currency: .euro, payerID: anna.id, split: .equal([anna.id, ben.id]))]
        let open = TripDetailViewModel.makeSummary(trip)
        #expect(!open.isSettled)
        #expect(open.hasExpenses, "balances button appears right after the first expense")
        #expect(open.perPerson.contains("15"))
        trip.settlements = [Settlement(fromID: ben.id, toID: anna.id, amount: 15)]
        #expect(TripDetailViewModel.makeSummary(trip).isSettled)
    }

    @Test func deletingExpenseAndTripUpdatesState() {
        let expense = Expense(title: "Taxi", amount: 30, currency: .euro, payerID: anna.id, split: .equal([anna.id]))
        let trip = Trip(name: "T", baseCurrency: .euro, participants: [anna], expenses: [expense])
        let store = makeStore(trip)
        let viewModel = TripDetailViewModel(tripID: trip.id, store: store)
        viewModel.deleteExpense(expense.id)
        #expect(viewModel.sections.isEmpty)
        viewModel.deleteTrip()
        #expect(viewModel.trip == nil)
        #expect(store.trips.isEmpty)
    }

    @Test func demoDataIsConsistent() {
        for trip in DemoData.trips() {
            for expense in trip.expenses {
                #expect(SplitCalculator.validate(total: expense.amount, split: expense.split, currency: expense.currency) == nil)
            }
            let sum = BalanceCalculator.balances(for: trip).reduce(Decimal(0)) { $0 + $1.net }
            #expect(sum == 0)
        }
    }
}
