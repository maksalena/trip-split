import SplitCore
import UIKit
import UniformTypeIdentifiers

/// Owns navigation flow so view controllers stay unaware of each other.
@MainActor
final class AppCoordinator: NSObject {
    private let navigationController: UINavigationController
    private let container: DependencyContainer
    private let files = TripFileService()
    /// Files opened before the store finished loading are handled right after.
    private var pendingURL: URL?

    init(navigationController: UINavigationController, container: DependencyContainer) {
        self.navigationController = navigationController
        self.container = container
        super.init()
    }

    func start() {
        let list = TripsListViewController(viewModel: TripsListViewModel(store: container.store), router: self)
        navigationController.setViewControllers([list], animated: false)
        Task {
            await container.store.load()
            openLaunchRouteIfNeeded()
            if let pendingURL {
                self.pendingURL = nil
                handleOpen(url: pendingURL)
            }
        }
    }

    /// `-route detail` opens the first trip on launch — used to automate App Store screenshots.
    private func openLaunchRouteIfNeeded() {
        let defaults = UserDefaults.standard
        guard let route = defaults.string(forKey: "route"), let first = container.store.trips.first else { return }
        showTrip(id: first.id)
        openSubroute(route, tripID: first.id)
    }

    private func openSubroute(_ route: String, tripID: UUID) {
        switch route {
        case "addExpense": showAddExpense(tripID: tripID)
        case "balances": showBalances(tripID: tripID)
        case "stats": showStatistics(tripID: tripID)
        case "editExpense":
            if let expense = container.store.trip(id: tripID)?.sortedExpenses.first(where: { $0.currency != .euro }) {
                showEditExpense(tripID: tripID, expenseID: expense.id)
            }
        default: break
        }
    }

    // MARK: - Import / export

    /// Entry point for `.tripsplit` files opened from AirDrop, Files, Mail or Messages.
    func handleOpen(url: URL) {
        guard container.store.isLoaded else {
            pendingURL = url
            return
        }
        do {
            importTrip(try files.readTrip(from: url))
        } catch {
            topPresenter.presentError(error)
        }
    }

    private func importTrip(_ trip: Trip) {
        let store = container.store
        if case .conflict(let existingName) = store.importTrip(trip) {
            let alert = UIAlertController(title: L10n.tr("import.conflict.title"),
                                          message: L10n.tr("import.conflict.message", existingName), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.tr("import.replace"), style: .destructive) { [weak self] _ in
                _ = store.importTrip(trip, resolution: .replace)
                self?.didImport(trip.id)
            })
            alert.addAction(UIAlertAction(title: L10n.tr("import.keepBoth"), style: .default) { [weak self] _ in
                _ = store.importTrip(trip, resolution: .keepBoth)
                if let newest = store.trips.first { self?.didImport(newest.id) }
            })
            alert.addAction(UIAlertAction(title: L10n.tr("common.cancel"), style: .cancel))
            topPresenter.present(alert, animated: true)
        } else {
            didImport(trip.id)
        }
    }

    private func didImport(_ id: UUID) {
        Haptics.success()
        navigationController.dismiss(animated: true)
        navigationController.popToRootViewController(animated: false)
        showTrip(id: id)
    }

    private func share(_ url: URL, from item: UIBarButtonItem?) {
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        activity.popoverPresentationController?.sourceItem = item
        topPresenter.present(activity, animated: true)
    }

    private var topPresenter: UIViewController {
        var top: UIViewController = navigationController
        while let presented = top.presentedViewController { top = presented }
        return top
    }

    private func presentModally(_ controller: UIViewController, from presenter: UIViewController? = nil) {
        let navigation = UINavigationController(rootViewController: controller)
        (presenter ?? navigationController.topViewController ?? navigationController).present(navigation, animated: true)
    }
}

extension AppCoordinator: TripsListRouting {
    func showCreateTrip() {
        let form = TripFormViewController(viewModel: TripFormViewModel(mode: .create)) { [weak self] trip in
            self?.container.store.add(trip)
            self?.showTrip(id: trip.id)
        }
        presentModally(form)
    }

    func showImportTrip() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.tripSplitTrip, .json], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        topPresenter.present(picker, animated: true)
    }

    func showTrip(id: UUID) {
        guard container.store.trip(id: id) != nil else { return }
        let viewModel = TripDetailViewModel(tripID: id, store: container.store)
        navigationController.pushViewController(TripDetailViewController(viewModel: viewModel, router: self), animated: true)
    }
}

extension AppCoordinator: TripDetailRouting {
    func showEditTrip(id: UUID) {
        guard let trip = container.store.trip(id: id) else { return }
        let form = TripFormViewController(viewModel: TripFormViewModel(mode: .edit(trip))) { [weak self] updated in
            self?.container.store.update(id) { $0 = updated }
        }
        presentModally(form)
    }

    func showAddExpense(tripID: UUID) {
        guard let trip = container.store.trip(id: tripID) else { return }
        presentExpenseForm(ExpenseFormViewModel(trip: trip, rates: container.rates), tripID: tripID)
    }

    func showEditExpense(tripID: UUID, expenseID: UUID) {
        guard let trip = container.store.trip(id: tripID),
              let expense = trip.expenses.first(where: { $0.id == expenseID }) else { return }
        presentExpenseForm(ExpenseFormViewModel(trip: trip, expense: expense, rates: container.rates), tripID: tripID)
    }

    private func presentExpenseForm(_ viewModel: ExpenseFormViewModel, tripID: UUID) {
        let store = container.store
        let form = ExpenseFormViewController(viewModel: viewModel, onSave: { expense in
            store.update(tripID) { trip in
                if let index = trip.expenses.firstIndex(where: { $0.id == expense.id }) {
                    trip.expenses[index] = expense
                } else {
                    trip.expenses.append(expense)
                }
            }
        }, onDelete: { expenseID in
            store.update(tripID) { $0.expenses.removeAll { $0.id == expenseID } }
        })
        presentModally(form)
    }

    func showStatistics(tripID: UUID) {
        guard let trip = container.store.trip(id: tripID) else { return }
        navigationController.pushViewController(StatisticsViewController(viewModel: StatisticsViewModel(trip: trip)), animated: true)
    }

    func shareTripFile(tripID: UUID, from item: UIBarButtonItem?) {
        guard let trip = container.store.trip(id: tripID) else { return }
        do { share(try files.exportTripFile(trip), from: item) } catch { topPresenter.presentError(error) }
    }

    func exportCSV(tripID: UUID, from item: UIBarButtonItem?) {
        guard let trip = container.store.trip(id: tripID) else { return }
        do { share(try files.exportCSV(trip), from: item) } catch { topPresenter.presentError(error) }
    }

    func showBalances(tripID: UUID) {
        let viewModel = BalancesViewModel(tripID: tripID, store: container.store)
        navigationController.pushViewController(BalancesViewController(viewModel: viewModel), animated: true)
    }

    func tripWasDeleted() {
        navigationController.popToRootViewController(animated: true)
    }
}

extension AppCoordinator: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        handleOpen(url: url)
    }
}
