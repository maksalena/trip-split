import Combine
import Foundation
import SplitCore

struct TripSummary: Hashable {
    let total: String
    let perPerson: String
    let expenseCount: String
    let status: String
    let isSettled: Bool
    let hasExpenses: Bool
}

struct ExpenseRow: Hashable {
    let id: UUID
    let title: String
    let subtitle: String
    let amount: String
    /// Original amount when paid in a foreign currency, e.g. "$120.00".
    let originalAmount: String?
    let category: ExpenseCategory
}

struct ExpenseDaySection: Hashable {
    let day: Date
    let title: String
    let rows: [ExpenseRow]
}

@MainActor
final class TripDetailViewModel {
    @Published private(set) var trip: Trip?
    @Published private(set) var summary: TripSummary?
    @Published private(set) var sections: [ExpenseDaySection] = []

    let tripID: UUID
    private let store: TripStore
    private let calendar: Calendar

    init(tripID: UUID, store: TripStore, calendar: Calendar = .current) {
        self.tripID = tripID
        self.store = store
        self.calendar = calendar
        store.publisher(for: tripID).assign(to: &$trip)
        $trip.compactMap { $0 }.map(Self.makeSummary).assign(to: &$summary)
        $trip.map { [calendar] trip in trip.map { Self.makeSections($0, calendar: calendar) } ?? [] }.assign(to: &$sections)
    }

    func deleteExpense(_ id: UUID) {
        store.update(tripID) { $0.expenses.removeAll { $0.id == id } }
    }

    func deleteTrip() {
        store.delete(tripID)
    }

    // MARK: - Mapping

    static func makeSummary(_ trip: Trip) -> TripSummary {
        let total = trip.totalSpent
        let count = max(trip.participants.count, 1)
        let perPerson = (total / Decimal(count)).rounded(scale: trip.baseCurrency.fractionDigits)
        let settled = BalanceCalculator.isSettled(trip)
        let transfers = BalanceCalculator.suggestedTransfers(for: trip).count
        let status: String
        if trip.expenses.isEmpty {
            status = L10n.tr("detail.status.empty")
        } else if settled {
            status = L10n.tr("detail.status.settled")
        } else {
            status = L10n.tr("detail.status.open", transfers)
        }
        return TripSummary(
            total: MoneyFormatter.string(total, trip.baseCurrency),
            perPerson: MoneyFormatter.string(perPerson, trip.baseCurrency),
            expenseCount: "\(trip.expenses.count)",
            status: status,
            isSettled: settled && !trip.expenses.isEmpty,
            hasExpenses: !trip.expenses.isEmpty
        )
    }

    static func makeSections(_ trip: Trip, calendar: Calendar) -> [ExpenseDaySection] {
        let grouped = Dictionary(grouping: trip.sortedExpenses) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { day in
            ExpenseDaySection(day: day, title: dayTitle(day, calendar: calendar),
                              rows: grouped[day, default: []].map { makeRow($0, trip: trip) })
        }
    }

    static func makeRow(_ expense: Expense, trip: Trip) -> ExpenseRow {
        let payer = trip.participant(expense.payerID)?.name ?? "?"
        let people = Set(expense.split.entries.filter { expense.split.method == .equal || $0.value > 0 }.map(\.participantID))
        let splitText: String
        if people.count == trip.participants.count, trip.participants.count > 1 {
            splitText = L10n.tr("detail.split.everyone")
        } else if people.count == 1, let only = people.first, let name = trip.participant(only)?.name {
            splitText = L10n.tr("detail.split.for", name)
        } else {
            splitText = L10n.tr("detail.split.people", people.count)
        }
        let isForeign = expense.currency != trip.baseCurrency
        return ExpenseRow(
            id: expense.id,
            title: expense.title,
            subtitle: L10n.tr("detail.paidBy", payer) + " · " + splitText,
            amount: MoneyFormatter.string(expense.baseAmount(in: trip.baseCurrency), trip.baseCurrency),
            originalAmount: isForeign ? MoneyFormatter.string(expense.amount, expense.currency) : nil,
            category: expense.category
        )
    }

    static func dayTitle(_ day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return L10n.tr("date.today") }
        if calendar.isDateInYesterday(day) { return L10n.tr("date.yesterday") }
        let sameYear = calendar.isDate(day, equalTo: Date(), toGranularity: .year)
        let text = day.formatted(sameYear ? .dateTime.weekday(.wide).day().month(.wide)
                                          : .dateTime.day().month(.wide).year())
        // Some languages (e.g. Russian) format weekdays in lowercase; headers should start capitalized.
        return text.prefix(1).localizedUppercase + text.dropFirst()
    }
}
