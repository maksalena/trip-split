import Combine
import Foundation
import SplitCore

struct TripRow: Hashable {
    let id: UUID
    let emoji: String
    let name: String
    let subtitle: String
    let total: String
    let isSettled: Bool
}

@MainActor
final class TripsListViewModel {
    @Published private(set) var rows: [TripRow] = []
    @Published private(set) var isLoaded = false

    private let store: TripStore
    private var cancellables = Set<AnyCancellable>()

    init(store: TripStore) {
        self.store = store
        store.$trips
            .map { $0.map(Self.makeRow) }
            .assign(to: &$rows)
        store.$isLoaded.assign(to: &$isLoaded)
    }

    func delete(_ id: UUID) {
        store.delete(id)
    }

    func name(of id: UUID) -> String? {
        store.trip(id: id)?.name
    }

    static func makeRow(_ trip: Trip) -> TripRow {
        let people = L10n.tr("trips.people.count", trip.participants.count)
        let expenses = L10n.tr("trips.expenses.count", trip.expenses.count)
        return TripRow(
            id: trip.id,
            emoji: trip.emoji,
            name: trip.name,
            subtitle: "\(people) · \(expenses)",
            total: MoneyFormatter.string(trip.totalSpent, trip.baseCurrency),
            isSettled: !trip.expenses.isEmpty && BalanceCalculator.isSettled(trip)
        )
    }
}
