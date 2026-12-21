import Combine
import Foundation
import SplitCore

/// Single source of truth for trips on the main actor.
/// Mutations update memory immediately (snappy UI) and are persisted through a serial save chain,
/// so writes for the same trip can never land out of order.
@MainActor
final class TripStore {
    @Published private(set) var trips: [Trip] = []
    @Published private(set) var isLoaded = false
    /// Emits persistence failures so the UI can show an alert.
    let errors = PassthroughSubject<Error, Never>()

    private let repository: TripRepository
    private let now: () -> Date
    private var pendingWrite: Task<Void, Never>?

    init(repository: TripRepository, now: @escaping () -> Date = Date.init) {
        self.repository = repository
        self.now = now
    }

    func load() async {
        do {
            trips = try await repository.loadAll()
        } catch {
            errors.send(error)
        }
        isLoaded = true
    }

    func trip(id: UUID) -> Trip? {
        trips.first { $0.id == id }
    }

    /// Publisher of a single trip; emits `nil` once the trip is deleted.
    func publisher(for id: UUID) -> AnyPublisher<Trip?, Never> {
        $trips.map { $0.first { $0.id == id } }.removeDuplicates().eraseToAnyPublisher()
    }

    func add(_ trip: Trip) {
        var trip = trip
        trip.updatedAt = now()
        trips.insert(trip, at: 0)
        persist(trip)
    }

    /// Applies `mutation` to the trip with `id`, bumps `updatedAt` and saves.
    @discardableResult
    func update(_ id: UUID, _ mutation: (inout Trip) -> Void) -> Trip? {
        guard let index = trips.firstIndex(where: { $0.id == id }) else { return nil }
        var trip = trips[index]
        mutation(&trip)
        trip.updatedAt = now()
        // Build the new array first: mutating a @Published array twice would emit a transient
        // state where the trip is missing, which subscribers would treat as a deletion.
        var updated = trips
        updated.remove(at: index)
        updated.insert(trip, at: 0)
        trips = updated
        persist(trip)
        return trip
    }

    func delete(_ id: UUID) {
        trips.removeAll { $0.id == id }
        enqueue { [repository] in try await repository.delete(id: id) }
    }

    /// Waits until every queued write is finished (used by tests and on app backgrounding).
    func flush() async {
        await pendingWrite?.value
    }

    private func persist(_ trip: Trip) {
        enqueue { [repository] in try await repository.save(trip) }
    }

    private func enqueue(_ operation: @escaping @Sendable () async throws -> Void) {
        let previous = pendingWrite
        pendingWrite = Task { [weak self] in
            await previous?.value
            do {
                try await operation()
            } catch {
                self?.errors.send(error)
            }
        }
    }
}
