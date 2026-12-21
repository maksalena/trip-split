import Combine
import Foundation
import SplitCore
import Testing
@testable import TripSplit

@MainActor
@Suite("TripStore")
struct TripStoreTests {
    @Test func loadsAddsUpdatesAndDeletes() async throws {
        let repository = InMemoryTripRepository()
        let store = TripStore(repository: repository)
        await store.load()
        #expect(store.isLoaded)
        #expect(store.trips.isEmpty)

        let first = Trip(name: "Lisbon", baseCurrency: .euro)
        let second = Trip(name: "Rome", baseCurrency: .euro)
        store.add(first)
        store.add(second)
        #expect(store.trips.map(\.name) == ["Rome", "Lisbon"])

        store.update(first.id) { $0.name = "Porto" }
        #expect(store.trips.map(\.name) == ["Porto", "Rome"], "updated trip moves to top")

        await store.flush()
        #expect(try await repository.loadAll().count == 2)

        store.delete(second.id)
        await store.flush()
        #expect(store.trip(id: second.id) == nil)
        #expect(try await repository.loadAll().map(\.name) == ["Porto"])
    }

    @Test func sequentialWritesKeepLastValue() async throws {
        let repository = InMemoryTripRepository()
        let store = TripStore(repository: repository)
        let trip = Trip(name: "0", baseCurrency: .euro)
        store.add(trip)
        for index in 1...50 { store.update(trip.id) { $0.name = "\(index)" } }
        await store.flush()
        #expect(try await repository.loadAll().first?.name == "50")
    }

    @Test func publisherEmitsNilAfterDeletion() async {
        let store = TripStore(repository: InMemoryTripRepository())
        let trip = Trip(name: "Lisbon", baseCurrency: .euro)
        store.add(trip)
        var received: [String?] = []
        let cancellable = store.publisher(for: trip.id).sink { received.append($0?.name) }
        store.update(trip.id) { $0.name = "Porto" }
        store.delete(trip.id)
        #expect(received == ["Lisbon", "Porto", nil])
        cancellable.cancel()
    }

    @Test func reportsErrors() async {
        struct Failing: TripRepository {
            struct Boom: Error {}
            func loadAll() async throws -> [Trip] { throw Boom() }
            func save(_ trip: Trip) async throws { throw Boom() }
            func delete(id: UUID) async throws { throw Boom() }
        }
        let store = TripStore(repository: Failing())
        var errorCount = 0
        let cancellable = store.errors.sink { _ in errorCount += 1 }
        await store.load()
        store.add(Trip(name: "X", baseCurrency: .euro))
        await store.flush()
        #expect(errorCount == 2)
        #expect(store.isLoaded)
        cancellable.cancel()
    }
}
