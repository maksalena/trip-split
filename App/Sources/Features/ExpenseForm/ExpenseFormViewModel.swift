import Combine
import Foundation
import SplitCore

/// Editing state for an expense. Keeps raw text for numeric inputs so typing is never "corrected" mid-edit.
@MainActor
final class ExpenseFormViewModel {
    enum ValidationError: Error, Equatable {
        case invalidAmount
        case invalidRate
        case split(SplitError)

        var message: String {
            switch self {
            case .invalidAmount: return L10n.tr("expenseForm.error.amount")
            case .invalidRate: return L10n.tr("expenseForm.error.rate")
            case .split(let error): return Self.message(for: error)
            }
        }

        private static func message(for error: SplitError) -> String {
            switch error {
            case .nonPositiveAmount: L10n.tr("expenseForm.error.amount")
            case .noParticipants: L10n.tr("expenseForm.error.noParticipants")
            case .negativeValue: L10n.tr("expenseForm.error.negative")
            case .exactSumMismatch: L10n.tr("expenseForm.error.exact")
            case .percentageSumMismatch: L10n.tr("expenseForm.error.percent")
            }
        }
    }

    struct ParticipantShare: Equatable {
        let participant: Participant
        let colorIndex: Int
        let isIncluded: Bool
        let valueText: String
        /// Resulting share in the expense currency, nil while the split is invalid.
        let share: Decimal?
    }

    enum RateState: Equatable {
        case idle
        case loading
        case loaded(String)
        case failed(String)
    }

    let trip: Trip
    let existing: Expense?
    @Published private(set) var rateState: RateState = .idle
    private let rates: ExchangeRateFetching?
    /// Once the user types a rate we never overwrite it automatically (only on explicit refresh).
    private var rateEditedByUser = false
    var title: String
    var amountText: String
    private(set) var currency: Currency
    var rateText: String
    var payerID: UUID
    var category: ExpenseCategory
    var date: Date
    var note: String
    private(set) var method: SplitMethod
    private(set) var included: Set<UUID>
    private(set) var valueTexts: [UUID: String]

    init(trip: Trip, expense: Expense? = nil, rates: ExchangeRateFetching? = nil, now: Date = Date()) {
        self.trip = trip
        self.rates = rates
        existing = expense
        // Rates stored on an existing expense are historical facts — don't silently replace them.
        rateEditedByUser = expense != nil
        if let expense {
            title = expense.title
            amountText = MoneyFormatter.plain(expense.amount, expense.currency)
            currency = expense.currency
            rateText = expense.currency == trip.baseCurrency ? "1" : Self.format(rate: expense.exchangeRate)
            payerID = expense.payerID
            category = expense.category
            date = expense.date
            note = expense.note
            method = expense.split.method
            included = Set(expense.split.entries.filter { expense.split.method == .equal || $0.value > 0 }.map(\.participantID))
            valueTexts = Dictionary(uniqueKeysWithValues: expense.split.entries.map {
                ($0.participantID, expense.split.method == .exact ? MoneyFormatter.plain($0.value, expense.currency)
                                                                  : Self.format(rate: $0.value))
            })
        } else {
            title = ""
            amountText = ""
            // Default to the currency used most recently in this trip — usually the local one.
            let lastUsed = trip.expenses.max { $0.date < $1.date }
            currency = lastUsed?.currency ?? trip.baseCurrency
            rateText = lastUsed.map { $0.currency == trip.baseCurrency ? "1" : Self.format(rate: $0.exchangeRate) } ?? "1"
            payerID = trip.participants.first?.id ?? UUID()
            category = .food
            date = now
            note = ""
            method = .equal
            included = Set(trip.participants.map(\.id))
            valueTexts = [:]
        }
    }

    // MARK: - Derived state

    var isEditing: Bool { existing != nil }
    var isForeignCurrency: Bool { currency != trip.baseCurrency }
    var amount: Decimal? { Decimal(userInput: amountText).flatMap { $0 > 0 ? $0.rounded(scale: currency.fractionDigits) : nil } }
    var rate: Decimal? { isForeignCurrency ? Decimal(userInput: rateText).flatMap { $0 > 0 ? $0 : nil } : 1 }

    var convertedAmount: Decimal? {
        guard let amount, let rate else { return nil }
        return (amount * rate).rounded(scale: trip.baseCurrency.fractionDigits)
    }

    var split: Split {
        switch method {
        case .equal:
            return .equal(trip.participants.map(\.id).filter(included.contains))
        case .exact, .percentage, .shares:
            return Split(method: method, entries: trip.participants.map {
                SplitEntry(participantID: $0.id, value: Decimal(userInput: valueTexts[$0.id] ?? "") ?? 0)
            })
        }
    }

    var shares: [UUID: Decimal]? {
        guard let amount else { return nil }
        return try? SplitCalculator.shares(of: amount, split: split, currency: currency)
    }

    var participantShares: [ParticipantShare] {
        let shares = shares
        return trip.participants.enumerated().map { index, person in
            ParticipantShare(participant: person, colorIndex: index, isIncluded: included.contains(person.id),
                             valueText: valueTexts[person.id] ?? "", share: shares.map { $0[person.id] ?? 0 })
        }
    }

    /// One-line hint under the split, e.g. "€2.50 left to assign" or "Total 90% of 100%".
    var splitStatus: String {
        switch method {
        case .equal:
            guard let amount, !included.isEmpty else { return L10n.tr("expenseForm.status.choose") }
            let each = (amount / Decimal(included.count)).rounded(scale: currency.fractionDigits)
            return L10n.tr("expenseForm.status.equal", MoneyFormatter.string(each, currency))
        case .exact:
            let assigned = split.entries.reduce(Decimal(0)) { $0 + $1.value }
            let left = (amount ?? 0) - assigned
            if left == 0 { return L10n.tr("expenseForm.status.exactDone") }
            let key = left > 0 ? "expenseForm.status.exactLeft" : "expenseForm.status.exactOver"
            return L10n.tr(key, MoneyFormatter.string(left.magnitude, currency))
        case .percentage:
            let total = split.entries.reduce(Decimal(0)) { $0 + $1.value }
            return L10n.tr("expenseForm.status.percent", Self.format(rate: total))
        case .shares:
            let total = split.entries.reduce(Decimal(0)) { $0 + $1.value }
            return L10n.tr("expenseForm.status.shares", Self.format(rate: total))
        }
    }

    var isSplitValid: Bool {
        guard let amount else { return false }
        return SplitCalculator.validate(total: amount, split: split, currency: currency) == nil
    }

    // MARK: - Mutations

    func setCurrency(_ newCurrency: Currency) {
        guard newCurrency != currency else { return }
        currency = newCurrency
        rateText = newCurrency == trip.baseCurrency ? "1" : ""
        rateEditedByUser = false
        rateState = .idle
    }

    func userEditedRate(_ text: String) {
        rateText = text
        rateEditedByUser = true
    }

    /// Whether opening the form / changing currency should fetch a rate automatically.
    var shouldAutoLoadRate: Bool { isForeignCurrency && !rateEditedByUser && rates != nil }

    /// Fetches the current rate. `force` (refresh button) overrides a manually typed rate.
    func loadRate(force: Bool = false) async {
        guard isForeignCurrency, let rates else { return }
        let requested = currency
        rateState = .loading
        do {
            let quote = try await rates.quote(from: requested, to: trip.baseCurrency, forceRefresh: force)
            guard requested == currency else { return } // user switched currency meanwhile
            if force || !rateEditedByUser {
                rateText = Self.format(rate: quote.rate.rate)
                rateEditedByUser = false
            }
            let day = quote.rate.rateDate.formatted(.dateTime.day().month(.abbreviated))
            rateState = .loaded(L10n.tr(quote.isStale ? "rate.stale" : "rate.fresh", day))
        } catch {
            guard requested == currency else { return }
            rateState = .failed(L10n.tr("rate.failed"))
        }
    }

    func setMethod(_ newMethod: SplitMethod) {
        guard newMethod != method else { return }
        method = newMethod
        prefillValues()
    }

    func toggle(_ participantID: UUID) {
        if included.contains(participantID) { included.remove(participantID) } else { included.insert(participantID) }
    }

    func setValue(_ text: String, for participantID: UUID) {
        valueTexts[participantID] = text
    }

    /// Spreads values sensibly when switching method so the user starts from a valid split.
    private func prefillValues() {
        let people = trip.participants.map(\.id).filter(included.contains)
        valueTexts = [:]
        guard !people.isEmpty else { return }
        switch method {
        case .equal:
            break
        case .shares:
            for id in people { valueTexts[id] = "1" }
        case .percentage:
            let parts = SplitCalculator.distribute(100, weights: people.map { ($0, 1) }, scale: 2)
            for id in people { valueTexts[id] = Self.format(rate: parts[id] ?? 0) }
        case .exact:
            guard let amount else { return }
            let parts = SplitCalculator.distribute(amount, weights: people.map { ($0, 1) }, scale: currency.fractionDigits)
            for id in people { valueTexts[id] = MoneyFormatter.plain(parts[id] ?? 0, currency) }
        }
    }

    // MARK: - Save

    func validate() -> ValidationError? {
        guard let amount else { return .invalidAmount }
        guard rate != nil else { return .invalidRate }
        if let error = SplitCalculator.validate(total: amount, split: split, currency: currency) { return .split(error) }
        return nil
    }

    /// Builds the expense; call only after `validate()` returned nil.
    func makeExpense() -> Expense {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var finalSplit = split
        if method != .equal { finalSplit.entries.removeAll { $0.value == 0 } }
        return Expense(
            id: existing?.id ?? UUID(),
            title: trimmed.isEmpty ? category.title : trimmed,
            amount: amount ?? 0,
            currency: currency,
            exchangeRate: rate ?? 1,
            payerID: payerID,
            split: finalSplit,
            category: category,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    static func format(rate: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 6
        return formatter.string(from: NSDecimalNumber(decimal: rate)) ?? "\(rate)"
    }
}
