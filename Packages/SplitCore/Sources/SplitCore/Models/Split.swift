import Foundation

/// How an expense is divided between participants.
public enum SplitMethod: String, CaseIterable, Codable, Sendable {
    /// Everyone included pays the same.
    case equal
    /// Each participant has an exact amount (sum must equal the total).
    case exact
    /// Each participant has a percentage (sum must equal 100).
    case percentage
    /// Weighted by shares, e.g. a couple = 2 shares.
    case shares
}

public struct SplitEntry: Hashable, Codable, Sendable {
    public var participantID: UUID
    /// Meaning depends on `SplitMethod`: ignored for `.equal`, amount, percent or share count otherwise.
    public var value: Decimal

    public init(participantID: UUID, value: Decimal = 1) {
        self.participantID = participantID
        self.value = value
    }
}

public struct Split: Hashable, Codable, Sendable {
    public var method: SplitMethod
    public var entries: [SplitEntry]

    public init(method: SplitMethod, entries: [SplitEntry]) {
        self.method = method
        self.entries = entries
    }

    public static func equal(_ participantIDs: [UUID]) -> Split {
        Split(method: .equal, entries: participantIDs.map { SplitEntry(participantID: $0) })
    }

    public var participantIDs: [UUID] { entries.map(\.participantID) }
}
