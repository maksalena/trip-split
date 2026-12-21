import Foundation
import SplitCore
import Testing
@testable import TripSplit

@MainActor
@Suite("Trip form")
struct TripFormViewModelTests {
    @Test func createModeStartsWithTwoEmptyParticipants() {
        let viewModel = TripFormViewModel(mode: .create, defaultCurrency: .usDollar)
        #expect(viewModel.participants.count == 2)
        #expect(viewModel.currency == .usDollar)
        #expect(!viewModel.canSave)
        #expect(viewModel.validate() == .emptyName)
    }

    @Test func createsTripTrimmingAndDroppingEmptyNames() {
        let viewModel = TripFormViewModel(mode: .create, defaultCurrency: .euro)
        viewModel.name = "  Lisbon "
        viewModel.renameParticipant(at: 0, to: " Anna ")
        viewModel.addParticipant()
        viewModel.renameParticipant(at: 2, to: "Ben")
        #expect(viewModel.validate() == nil)
        let trip = viewModel.makeTrip()
        #expect(trip.name == "Lisbon")
        #expect(trip.participants.map(\.name) == ["Anna", "Ben"])
    }

    @Test func rejectsDuplicatesCaseInsensitively() {
        let viewModel = TripFormViewModel(mode: .create)
        viewModel.name = "Trip"
        viewModel.renameParticipant(at: 0, to: "Anna")
        viewModel.renameParticipant(at: 1, to: "anna")
        #expect(viewModel.validate() == .duplicateParticipant("anna"))
    }

    @Test func requiresParticipants() {
        let viewModel = TripFormViewModel(mode: .create)
        viewModel.name = "Trip"
        #expect(viewModel.validate() == .noParticipants)
    }

    @Test func editModeLocksInvolvedParticipantsAndCurrency() {
        let anna = Participant(name: "Anna"), ben = Participant(name: "Ben"), chris = Participant(name: "Chris")
        let expense = Expense(title: "Taxi", amount: 20, currency: .euro, payerID: anna.id, split: .equal([anna.id, ben.id]))
        let trip = Trip(name: "Rome", baseCurrency: .euro, participants: [anna, ben, chris], expenses: [expense])
        let viewModel = TripFormViewModel(mode: .edit(trip))
        #expect(!viewModel.canChangeCurrency)
        #expect(!viewModel.canRemoveParticipant(at: 0))
        #expect(viewModel.canRemoveParticipant(at: 2))
        viewModel.removeParticipant(at: 0) // ignored
        viewModel.removeParticipant(at: 2)
        viewModel.currency = .usDollar
        viewModel.renameParticipant(at: 1, to: "Benjamin")
        let updated = viewModel.makeTrip()
        #expect(updated.participants.map(\.name) == ["Anna", "Benjamin"])
        #expect(updated.baseCurrency == .euro, "currency is locked once expenses exist")
        #expect(updated.expenses == trip.expenses)
        #expect(updated.id == trip.id)
    }

    @Test func lockedParticipantCannotBeBlanked() {
        let anna = Participant(name: "Anna")
        let expense = Expense(title: "Taxi", amount: 20, currency: .euro, payerID: anna.id, split: .equal([anna.id]))
        let viewModel = TripFormViewModel(mode: .edit(Trip(name: "X", baseCurrency: .euro, participants: [anna], expenses: [expense])))
        viewModel.renameParticipant(at: 0, to: "  ")
        #expect(viewModel.validate() != nil)
    }
}

@MainActor
@Suite("Trips list")
struct TripsListViewModelTests {
    @Test func rowsReflectStore() async {
        let store = TripStore(repository: InMemoryTripRepository())
        let viewModel = TripsListViewModel(store: store)
        let anna = Participant(name: "Anna")
        store.add(Trip(name: "Lisbon", baseCurrency: .euro, participants: [anna],
                       expenses: [Expense(title: "A", amount: 12, currency: .euro, payerID: anna.id, split: .equal([anna.id]))]))
        #expect(viewModel.rows.count == 1)
        #expect(viewModel.rows[0].name == "Lisbon")
        #expect(viewModel.rows[0].total.contains("12"))
        #expect(viewModel.rows[0].isSettled, "single person paying for themself is settled")
        viewModel.delete(viewModel.rows[0].id)
        #expect(viewModel.rows.isEmpty)
    }

    @Test func pluralsAreLocalized() throws {
        let english = try #require(L10n.bundle(for: "en"))
        let russian = try #require(L10n.bundle(for: "ru"))
        #expect(L10n.tr("trips.people.count", 1, bundle: english) == "1 person")
        #expect(L10n.tr("trips.people.count", 3, bundle: english) == "3 people")
        #expect(L10n.tr("trips.people.count", 1, bundle: russian) == "1 участник")
        #expect(L10n.tr("trips.people.count", 3, bundle: russian) == "3 участника")
        #expect(L10n.tr("trips.people.count", 5, bundle: russian) == "5 участников")
        #expect(L10n.tr("trips.expenses.count", 0, bundle: english) == "no expenses")
    }

    /// Every key in English must exist in Russian and vice versa.
    @Test func translationsAreComplete() throws {
        func keys(_ language: String) throws -> Set<String> {
            let bundle = try #require(L10n.bundle(for: language))
            let url = try #require(bundle.url(forResource: "Localizable", withExtension: "strings"))
            let dictionary = try #require(NSDictionary(contentsOf: url) as? [String: String])
            return Set(dictionary.keys)
        }
        #expect(try keys("en") == keys("ru"))
    }
}
