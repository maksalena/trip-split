import Foundation
import SplitCore

@MainActor
final class TripFormViewModel {
    enum Mode {
        case create
        case edit(Trip)
    }

    struct ParticipantDraft: Equatable {
        let id: UUID
        var name: String
        /// Involved in expenses/settlements: renaming is fine, deleting is not.
        let isLocked: Bool
    }

    enum ValidationError: Error, Equatable {
        case emptyName
        case noParticipants
        case duplicateParticipant(String)

        var message: String {
            switch self {
            case .emptyName: L10n.tr("tripForm.error.name")
            case .noParticipants: L10n.tr("tripForm.error.participants")
            case .duplicateParticipant(let name): L10n.tr("tripForm.error.duplicate", name)
            }
        }
    }

    let mode: Mode
    var name: String
    var emoji: String
    var currency: Currency
    private(set) var participants: [ParticipantDraft]

    init(mode: Mode, defaultCurrency: Currency = TripFormViewModel.localeCurrency, ownerName: String? = nil) {
        self.mode = mode
        switch mode {
        case .create:
            name = ""
            emoji = EmojiPickerCell.options[0]
            currency = defaultCurrency
            participants = [ParticipantDraft(id: UUID(), name: ownerName ?? "", isLocked: false),
                            ParticipantDraft(id: UUID(), name: "", isLocked: false)]
        case .edit(let trip):
            name = trip.name
            emoji = trip.emoji
            currency = trip.baseCurrency
            participants = trip.participants.map {
                ParticipantDraft(id: $0.id, name: $0.name, isLocked: !trip.canRemoveParticipant($0.id))
            }
        }
    }

    static var localeCurrency: Currency {
        let code = Locale.current.currency?.identifier ?? "EUR"
        return Currency.supported.first { $0.code == code } ?? .euro
    }

    var title: String {
        if case .edit = mode { return L10n.tr("tripForm.edit.title") }
        return L10n.tr("tripForm.new.title")
    }

    /// Base currency is fixed once expenses exist — changing it would silently re-value history.
    var canChangeCurrency: Bool {
        if case .edit(let trip) = mode { return trip.expenses.isEmpty }
        return true
    }

    var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    func addParticipant() {
        participants.append(ParticipantDraft(id: UUID(), name: "", isLocked: false))
    }

    func renameParticipant(at index: Int, to name: String) {
        guard participants.indices.contains(index) else { return }
        participants[index].name = name
    }

    func canRemoveParticipant(at index: Int) -> Bool {
        participants.indices.contains(index) && !participants[index].isLocked
    }

    func removeParticipant(at index: Int) {
        guard canRemoveParticipant(at: index) else { return }
        participants.remove(at: index)
    }

    func validate() -> ValidationError? {
        guard canSave else { return .emptyName }
        let names = cleanedParticipants.map { $0.name.lowercased() }
        guard !names.isEmpty else { return .noParticipants }
        var seen = Set<String>()
        for (index, name) in names.enumerated() where !seen.insert(name).inserted {
            return .duplicateParticipant(cleanedParticipants[index].name)
        }
        // Locked participants must keep a name, otherwise expenses would reference a ghost.
        if participants.contains(where: { $0.isLocked && $0.name.trimmingCharacters(in: .whitespaces).isEmpty }) {
            return .noParticipants
        }
        return nil
    }

    /// Builds the resulting trip. Call only after `validate()` returned nil.
    func makeTrip() -> Trip {
        let people = cleanedParticipants.map { Participant(id: $0.id, name: $0.name) }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .create:
            return Trip(name: trimmedName, emoji: emoji, baseCurrency: currency, participants: people)
        case .edit(var trip):
            trip.name = trimmedName
            trip.emoji = emoji
            if canChangeCurrency { trip.baseCurrency = currency }
            trip.participants = people
            return trip
        }
    }

    private var cleanedParticipants: [ParticipantDraft] {
        participants.compactMap {
            let trimmed = $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : ParticipantDraft(id: $0.id, name: trimmed, isLocked: $0.isLocked)
        }
    }
}
