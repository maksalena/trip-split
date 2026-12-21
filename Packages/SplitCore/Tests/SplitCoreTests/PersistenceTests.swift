import Foundation
import Testing
@testable import SplitCore

@Suite("Persistence")
struct PersistenceTests {
    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("TripSplitTests-\(UUID().uuidString)")
    }

    @Test func documentRoundTripPreservesDecimals() throws {
        let expense = Fixtures.equalExpense(Decimal(string: "0.1")! + Decimal(string: "0.2")!,
                                            paidBy: Fixtures.anna, among: [Fixtures.anna, Fixtures.ben])
        let trip = Fixtures.trip(expenses: [expense])
        let decoded = try TripDocument.decode(TripDocument(trip: trip).encoded()).trip
        #expect(decoded.expenses.first?.amount == Decimal(string: "0.3"))
        #expect(decoded.participants == trip.participants)
    }

    @Test func rejectsFutureVersions() throws {
        let data = try TripDocument(trip: Fixtures.trip(), version: 99).encoded()
        #expect(throws: TripDocumentError.unsupportedVersion(99)) { try TripDocument.decode(data) }
    }

    @Test func fileRepositorySaveLoadDelete() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = FileTripRepository(directory: directory)
        var older = Fixtures.trip()
        older.updatedAt = Date(timeIntervalSince1970: 0)
        let newer = Trip(name: "Rome", baseCurrency: .euro)
        try await repository.save(older)
        try await repository.save(newer)

        let loaded = try await repository.loadAll()
        #expect(loaded.map(\.id) == [newer.id, older.id])

        try await repository.delete(id: older.id)
        #expect(try await repository.loadAll().map(\.id) == [newer.id])
    }

    @Test func corruptedFileDoesNotBreakLoading() async throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let repository = FileTripRepository(directory: directory)
        try await repository.save(Fixtures.trip())
        try Data("garbage".utf8).write(to: directory.appendingPathComponent("broken.json"))
        #expect(try await repository.loadAll().count == 1)
    }
}

@Suite("Date encoding")
struct DateEncodingTests {
    @Test func datesRoundTripExactlyAcrossRepeatedSaves() throws {
        var trip = Fixtures.trip()
        trip.createdAt = Date(timeIntervalSince1970: 1_796_947_200.123456789)
        trip.updatedAt = Date()
        var current = trip
        for _ in 0..<5 { current = try TripDocument.decode(TripDocument(trip: current).encoded()).trip }
        #expect(current == trip)
    }

    @Test func readsLegacyISODates() throws {
        let json = String(decoding: try TripDocument(trip: Fixtures.trip()).encoded(), as: UTF8.self)
            .replacingOccurrences(of: #"("createdAt" : )[0-9.]+"#, with: "$1\"2026-12-11T10:00:00Z\"", options: .regularExpression)
            .replacingOccurrences(of: #"("updatedAt" : )[0-9.]+"#, with: "$1\"2026-12-11T10:00:00.250Z\"", options: .regularExpression)
        let decoded = try TripDocument.decode(Data(json.utf8)).trip
        #expect(Calendar(identifier: .gregorian).component(.year, from: decoded.createdAt) == 2026)
        #expect(decoded.updatedAt.timeIntervalSince(decoded.createdAt) == 0.25)
        #expect(decoded.createdAt == Date(timeIntervalSince1970: 1_796_983_200), "no-fraction legacy dates parse via the fallback")
    }
}
