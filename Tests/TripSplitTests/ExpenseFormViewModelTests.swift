import Foundation
import SplitCore
import Testing
@testable import TripSplit

@MainActor
@Suite("Expense form")
struct ExpenseFormViewModelTests {
    let anna = Participant(name: "Anna")
    let ben = Participant(name: "Ben")
    let chris = Participant(name: "Chris")
    var trip: Trip { Trip(name: "T", baseCurrency: .euro, participants: [anna, ben, chris]) }

    @Test func newExpenseDefaults() {
        let viewModel = ExpenseFormViewModel(trip: trip)
        #expect(viewModel.method == .equal)
        #expect(viewModel.included.count == 3)
        #expect(viewModel.payerID == anna.id)
        #expect(viewModel.currency == .euro)
        #expect(viewModel.validate() == .invalidAmount)
    }

    @Test func equalSplitPreviewAndSave() {
        let viewModel = ExpenseFormViewModel(trip: trip)
        viewModel.amountText = "100"
        viewModel.toggle(chris.id)
        #expect(viewModel.shares == [anna.id: 50, ben.id: 50])
        #expect(viewModel.validate() == nil)
        let expense = viewModel.makeExpense()
        #expect(expense.title == ExpenseCategory.food.title, "empty title falls back to category")
        #expect(expense.split == .equal([anna.id, ben.id]))
    }

    @Test func excludingEveryoneIsInvalid() {
        let viewModel = ExpenseFormViewModel(trip: trip)
        viewModel.amountText = "10"
        [anna, ben, chris].forEach { viewModel.toggle($0.id) }
        #expect(viewModel.validate() == .split(.noParticipants))
    }

    @Test func switchingMethodsPrefillsValidValues() {
        let viewModel = ExpenseFormViewModel(trip: trip)
        viewModel.amountText = "10"
        viewModel.setMethod(.percentage)
        #expect(viewModel.isSplitValid, "prefilled percentages sum to 100")
        viewModel.setMethod(.exact)
        #expect(viewModel.isSplitValid, "prefilled amounts sum to total")
        #expect(viewModel.shares?.values.reduce(0, +) == 10)
        viewModel.setMethod(.shares)
        #expect(viewModel.isSplitValid)
    }

    @Test func exactSplitStatusAndValidation() {
        let viewModel = ExpenseFormViewModel(trip: trip)
        viewModel.amountText = "10"
        viewModel.setMethod(.exact)
        viewModel.setValue("7", for: anna.id)
        viewModel.setValue("0", for: ben.id)
        viewModel.setValue("", for: chris.id)
        #expect(viewModel.validate() == .split(.exactSumMismatch(expected: 10, actual: 7)))
        #expect(viewModel.splitStatus.contains("3"))
        viewModel.setValue("3", for: chris.id)
        #expect(viewModel.validate() == nil)
        let expense = viewModel.makeExpense()
        #expect(expense.split.entries.map(\.participantID) == [anna.id, chris.id], "zero entries are dropped")
    }

    @Test func foreignCurrencyNeedsRate() {
        let viewModel = ExpenseFormViewModel(trip: trip)
        viewModel.amountText = "100"
        viewModel.setCurrency(.usDollar)
        #expect(viewModel.isForeignCurrency)
        #expect(viewModel.validate() == .invalidRate)
        viewModel.rateText = "0,92"
        #expect(viewModel.convertedAmount == 92)
        #expect(viewModel.validate() == nil)
        #expect(viewModel.makeExpense().exchangeRate == Decimal(string: "0.92"))
        viewModel.setCurrency(.euro)
        #expect(viewModel.rate == 1)
    }

    @Test func editingRestoresState() {
        let expense = Expense(title: "Hotel", amount: Decimal(string: "120.5")!, currency: .usDollar,
                              exchangeRate: Decimal(string: "0.9")!, payerID: ben.id,
                              split: Split(method: .shares, entries: [SplitEntry(participantID: anna.id, value: 2),
                                                                      SplitEntry(participantID: ben.id, value: 1)]),
                              category: .lodging, note: "2 nights")
        var trip = trip
        trip.expenses = [expense]
        let viewModel = ExpenseFormViewModel(trip: trip, expense: expense)
        #expect(viewModel.isEditing)
        #expect(viewModel.amount == Decimal(string: "120.5"))
        #expect(viewModel.method == .shares)
        #expect(viewModel.rate == Decimal(string: "0.9"))
        #expect(viewModel.validate() == nil)
        let saved = viewModel.makeExpense()
        #expect(saved == expense)
    }

    @Test func newExpenseRemembersLastCurrencyAndRate() {
        var trip = trip
        trip.expenses = [Expense(title: "A", amount: 1, currency: .usDollar, exchangeRate: Decimal(string: "0.9")!,
                                 payerID: anna.id, split: .equal([anna.id]))]
        let viewModel = ExpenseFormViewModel(trip: trip)
        #expect(viewModel.currency == .usDollar)
        #expect(viewModel.rate == Decimal(string: "0.9"))
    }
}

/// Scripted rate source for view-model tests.
final class StubRates: ExchangeRateFetching, @unchecked Sendable {
    var result: Result<RateQuote, Error>
    private(set) var forcedCalls = 0
    init(rate: Decimal, stale: Bool = false) {
        let date = Date(timeIntervalSince1970: 1_796_947_200)
        result = .success(RateQuote(rate: ExchangeRate(from: .usDollar, to: .euro, rate: rate, rateDate: date, fetchedAt: date),
                                    isStale: stale))
    }
    func quote(from: Currency, to: Currency, forceRefresh: Bool) async throws -> RateQuote {
        if forceRefresh { forcedCalls += 1 }
        return try result.get()
    }
}

@MainActor
@Suite("Expense form rates")
struct ExpenseFormRateTests {
    let anna = Participant(name: "Anna")
    var trip: Trip { Trip(name: "T", baseCurrency: .euro, participants: [anna]) }

    @Test func autoLoadsRateForForeignCurrency() async {
        let viewModel = ExpenseFormViewModel(trip: trip, rates: StubRates(rate: Decimal(string: "0.92421")!))
        #expect(!viewModel.shouldAutoLoadRate, "base currency needs no rate")
        viewModel.setCurrency(.usDollar)
        #expect(viewModel.shouldAutoLoadRate)
        await viewModel.loadRate()
        #expect(viewModel.rate == Decimal(string: "0.92421"))
        guard case .loaded(let info) = viewModel.rateState else { Issue.record("expected loaded"); return }
        #expect(!info.isEmpty)
    }

    @Test func manualRateIsKeptUnlessForced() async {
        let rates = StubRates(rate: Decimal(string: "0.9")!)
        let viewModel = ExpenseFormViewModel(trip: trip, rates: rates)
        viewModel.setCurrency(.usDollar)
        viewModel.userEditedRate("0.8")
        #expect(!viewModel.shouldAutoLoadRate)
        await viewModel.loadRate(force: false)
        #expect(viewModel.rate == Decimal(string: "0.8"))
        await viewModel.loadRate(force: true)
        #expect(viewModel.rate == Decimal(string: "0.9"))
        #expect(rates.forcedCalls == 1)
    }

    @Test func existingExpenseKeepsHistoricalRate() {
        let expense = Expense(title: "A", amount: 10, currency: .usDollar, exchangeRate: Decimal(string: "0.85")!,
                              payerID: anna.id, split: .equal([anna.id]))
        let viewModel = ExpenseFormViewModel(trip: trip, expense: expense, rates: StubRates(rate: 1))
        #expect(!viewModel.shouldAutoLoadRate)
    }

    @Test func failureAndStaleStates() async {
        let rates = StubRates(rate: 1, stale: true)
        let viewModel = ExpenseFormViewModel(trip: trip, rates: rates)
        viewModel.amountText = "10"
        viewModel.setCurrency(.usDollar)
        await viewModel.loadRate()
        #expect(viewModel.rateState == .loaded(L10n.tr("rate.stale", Date(timeIntervalSince1970: 1_796_947_200)
            .formatted(.dateTime.day().month(.abbreviated)))))
        rates.result = .failure(URLError(.notConnectedToInternet))
        viewModel.setCurrency(.euro)
        viewModel.setCurrency(.usDollar)
        await viewModel.loadRate()
        #expect(viewModel.rateState == .failed(L10n.tr("rate.failed")))
        #expect(viewModel.validate() == .invalidRate, "user must type a rate manually")
    }
}
