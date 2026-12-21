import Foundation
import SplitCore
import Testing
@testable import TripSplit

@MainActor
@Suite("Import / export")
struct ImportExportTests {
    private func service() -> TripFileService {
        TripFileService(directory: FileManager.default.temporaryDirectory.appendingPathComponent("ts-\(UUID().uuidString)"))
    }

    @Test func tripFileRoundTrip() throws {
        let trip = DemoData.trips()[0]
        let files = service()
        let url = try files.exportTripFile(trip)
        #expect(url.pathExtension == "tripsplit")
        #expect(url.lastPathComponent == L10n.tr("demo.trip.lisbon") + ".tripsplit")
        #expect(try files.readTrip(from: url) == trip, "lossless round trip, including dates")
    }

    @Test func csvHasBOMAndLocalizedHeader() throws {
        let url = try service().exportCSV(DemoData.trips()[0])
        let data = try Data(contentsOf: url)
        #expect(Array(data.prefix(3)) == [0xEF, 0xBB, 0xBF])
        let text = String(decoding: data.dropFirst(3), as: UTF8.self)
        #expect(text.hasPrefix(L10n.tr("csv.date")))
        #expect(text.contains("Chloé"))
    }

    @Test func rejectsGarbageFiles() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bad-\(UUID().uuidString).tripsplit")
        try Data("not json".utf8).write(to: url)
        #expect(throws: TripFileError.self) { try service().readTrip(from: url) }
    }

    @Test(arguments: [("Lisbon 2027", "Lisbon 2027"), ("a/b:c", "a-b-c"), ("   ", "Trip"), ("", "Trip")])
    func sanitizesFileNames(input: String, expected: String) {
        #expect(TripFileService.sanitized(input) == expected)
    }

    @Test func importConflictResolution() {
        let store = TripStore(repository: InMemoryTripRepository())
        let trip = DemoData.trips()[0]
        #expect(store.importTrip(trip) == .added)
        var received = trip
        received.expenses.removeAll()
        #expect(store.importTrip(received) == .conflict(existingName: L10n.tr("demo.trip.lisbon")))
        #expect(store.trips.count == 1, "nothing changes until the user decides")

        #expect(store.importTrip(received, resolution: .keepBoth) == .added)
        #expect(store.trips.count == 2)
        #expect(store.trips[0].id != trip.id)
        #expect(store.trips[0].name == L10n.tr("import.copyName", L10n.tr("demo.trip.lisbon")))

        #expect(store.importTrip(received, resolution: .replace) == .added)
        #expect(store.trip(id: trip.id)?.expenses.isEmpty == true)
        #expect(store.trips.count == 2)
    }

    @Test func statisticsViewModelMapsDemoTrip() {
        let viewModel = StatisticsViewModel(trip: DemoData.trips()[0])
        #expect(!viewModel.isEmpty)
        #expect(viewModel.categories.first?.title == ExpenseCategory.lodging.title)
        #expect(viewModel.categories.first?.relative == 1)
        #expect(viewModel.people.count == 4)
        #expect(viewModel.days.count == 4)
        #expect(viewModel.days.contains { $0.relative == 1 })
        #expect(StatisticsViewModel(trip: Trip(name: "E", baseCurrency: .euro)).isEmpty)
    }
}
