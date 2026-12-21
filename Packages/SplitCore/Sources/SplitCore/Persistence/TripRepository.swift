import Foundation

/// Storage abstraction — swap `FileTripRepository` for a CloudKit-backed one without touching UI code.
public protocol TripRepository: Sendable {
    func loadAll() async throws -> [Trip]
    func save(_ trip: Trip) async throws
    func delete(id: UUID) async throws
}

/// Versioned on-disk envelope so the format can evolve safely.
public struct TripDocument: Codable, Sendable {
    public static let currentVersion = 1
    public var version: Int
    public var trip: Trip

    public init(trip: Trip, version: Int = TripDocument.currentVersion) {
        self.version = version
        self.trip = trip
    }

    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        // Date's native value (seconds since 2001 as a Double) is lossless — JSON writes the shortest
        // round-tripping form. ISO-8601 strings drift by a millisecond per save/load cycle, and
        // "since 1970" adds an offset that costs floating-point precision.
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.timeIntervalSinceReferenceDate)
        }
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            if let seconds = try? container.decode(Double.self) {
                return Date(timeIntervalSinceReferenceDate: seconds)
            }
            // Backward compatibility with ISO-8601 strings.
            let text = try container.decode(String.self)
            // Note: `try? a ?? b` would bind `??` inside `try?` and never reach the fallback.
            if let date = (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text))
                ?? (try? Date.ISO8601FormatStyle().parse(text)) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(text)")
        }
        return decoder
    }

    public func encoded() throws -> Data { try TripDocument.encoder().encode(self) }

    public static func decode(_ data: Data) throws -> TripDocument {
        let document = try decoder().decode(TripDocument.self, from: data)
        guard document.version <= currentVersion else { throw TripDocumentError.unsupportedVersion(document.version) }
        return document
    }
}

public enum TripDocumentError: Error, Equatable {
    case unsupportedVersion(Int)
}

/// Stores each trip as a JSON file: `<directory>/<trip-id>.json`. Writes are atomic.
public actor FileTripRepository: TripRepository {
    private let directory: URL
    private let fileManager = FileManager.default

    public init(directory: URL) {
        self.directory = directory
    }

    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Trips", isDirectory: true)
    }

    public func loadAll() async throws -> [Trip] {
        try ensureDirectory()
        let files = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        var trips: [Trip] = []
        for file in files {
            // A single corrupted file must not make all other trips disappear.
            if let data = try? Data(contentsOf: file), let document = try? TripDocument.decode(data) {
                trips.append(document.trip)
            }
        }
        return trips.sorted { $0.updatedAt > $1.updatedAt }
    }

    public func save(_ trip: Trip) async throws {
        try ensureDirectory()
        let data = try TripDocument(trip: trip).encoded()
        try data.write(to: url(for: trip.id), options: [.atomic, .completeFileProtection])
    }

    public func delete(id: UUID) async throws {
        let url = url(for: id)
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    private func url(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).json")
    }

    private func ensureDirectory() throws {
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }
}

/// In-memory implementation for tests and SwiftUI/UIKit previews.
public actor InMemoryTripRepository: TripRepository {
    private var storage: [UUID: Trip]

    public init(trips: [Trip] = []) {
        storage = Dictionary(uniqueKeysWithValues: trips.map { ($0.id, $0) })
    }

    public func loadAll() async throws -> [Trip] {
        storage.values.sorted { $0.updatedAt > $1.updatedAt }
    }

    public func save(_ trip: Trip) async throws { storage[trip.id] = trip }

    public func delete(id: UUID) async throws { storage[id] = nil }
}
