import Foundation
import SplitCore
import UniformTypeIdentifiers

extension UTType {
    /// `.tripsplit` documents — declared in Info.plist as an exported type.
    static let tripSplitTrip = UTType(exportedAs: "com.tripsplit.trip", conformingTo: .json)
}

enum TripFileError: LocalizedError {
    case unreadable
    case unsupportedVersion

    var errorDescription: String? {
        switch self {
        case .unreadable: L10n.tr("import.error.unreadable")
        case .unsupportedVersion: L10n.tr("import.error.version")
        }
    }
}

/// Writes trips to shareable files (AirDrop, Messages, Files) and reads them back.
struct TripFileService {
    var directory: URL = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)

    func exportTripFile(_ trip: Trip) throws -> URL {
        try write(TripDocument(trip: trip).encoded(), name: trip.name, extension: "tripsplit")
    }

    func exportCSV(_ trip: Trip) throws -> URL {
        let headers = CSVExporter.Headers(
            date: L10n.tr("csv.date"), title: L10n.tr("csv.title"), category: L10n.tr("csv.category"),
            amount: L10n.tr("csv.amount"), currency: L10n.tr("csv.currency"), rate: L10n.tr("csv.rate"),
            paidBy: L10n.tr("csv.paidBy"), shareOf: L10n.tr("csv.shareOf"), payment: L10n.tr("csv.payment"))
        // UTF-8 BOM so Excel detects the encoding (names like "Chloé").
        let data = Data([0xEF, 0xBB, 0xBF]) + Data(CSVExporter.csv(for: trip, headers: headers).utf8)
        return try write(data, name: trip.name, extension: "csv")
    }

    func readTrip(from url: URL) throws -> Trip {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw TripFileError.unreadable }
        do {
            return try TripDocument.decode(data).trip
        } catch TripDocumentError.unsupportedVersion {
            throw TripFileError.unsupportedVersion
        } catch {
            throw TripFileError.unreadable
        }
    }

    private func write(_ data: Data, name: String, extension ext: String) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(Self.sanitized(name)).appendingPathExtension(ext)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func sanitized(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:").union(.newlines).union(.controlCharacters)
        let cleaned = name.components(separatedBy: invalid).joined(separator: "-").trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Trip" : String(cleaned.prefix(60))
    }
}

extension TripStore {
    enum ImportOutcome: Equatable {
        case added
        /// A trip with the same id exists; caller must choose `replace` or `keepBoth`.
        case conflict(existingName: String)
    }

    func importTrip(_ trip: Trip, resolution: ImportResolution? = nil) -> ImportOutcome {
        guard let existing = self.trip(id: trip.id) else {
            add(trip)
            return .added
        }
        switch resolution {
        case .replace?:
            update(trip.id) { $0 = trip }
            return .added
        case .keepBoth?:
            let copy = Trip(name: L10n.tr("import.copyName", trip.name), emoji: trip.emoji, baseCurrency: trip.baseCurrency,
                        participants: trip.participants, expenses: trip.expenses, settlements: trip.settlements,
                        createdAt: trip.createdAt)
            add(copy)
            return .added
        case nil:
            return .conflict(existingName: existing.name)
        }
    }

    enum ImportResolution {
        case replace
        case keepBoth
    }
}
