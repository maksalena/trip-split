import Combine
import UIKit

@MainActor
protocol TripsListRouting: AnyObject {
    func showCreateTrip()
    func showTrip(id: UUID)
    func showImportTrip()
}

final class TripsListViewController: UIViewController {
    private enum Section { case main }

    private let viewModel: TripsListViewModel
    private weak var router: TripsListRouting?
    private var cancellables = Set<AnyCancellable>()
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private var dataSource: UICollectionViewDiffableDataSource<Section, TripRow>!
    private lazy var emptyState = EmptyStateView(
        symbol: "suitcase.rolling",
        title: L10n.tr("trips.empty.title"),
        message: L10n.tr("trips.empty.message"),
        actionTitle: L10n.tr("trips.empty.action")
    )

    init(viewModel: TripsListViewModel, router: TripsListRouting) {
        self.viewModel = viewModel
        self.router = router
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.tr("trips.title")
        view.backgroundColor = Theme.Color.background
        configureNavigationItem()
        configureCollectionView()
        configureEmptyState()
        bind()
    }

    private func configureNavigationItem() {
        let add = UIBarButtonItem(systemItem: .add, primaryAction: UIAction { [weak self] _ in self?.router?.showCreateTrip() })
        add.accessibilityIdentifier = "trips.add"
        add.accessibilityLabel = L10n.tr("trips.new")
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: UIMenu(children: [
            UIAction(title: L10n.tr("trips.import"), image: UIImage(systemName: "square.and.arrow.down")) { [weak self] _ in
                self?.router?.showImportTrip()
            }
        ]))
        more.accessibilityLabel = L10n.tr("common.more")
        more.accessibilityIdentifier = "trips.more"
        navigationItem.rightBarButtonItems = [add, more]
    }

    private func makeLayout() -> UICollectionViewLayout {
        var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
        config.backgroundColor = Theme.Color.background
        config.trailingSwipeActionsConfigurationProvider = { [weak self] indexPath in
            guard let self, let row = dataSource.itemIdentifier(for: indexPath) else { return nil }
            let delete = UIContextualAction(style: .destructive, title: L10n.tr("common.delete")) { [weak self] _, _, done in
                self?.confirmDelete(row, done: done)
            }
            delete.image = UIImage(systemName: "trash")
            return UISwipeActionsConfiguration(actions: [delete])
        }
        return UICollectionViewCompositionalLayout.list(using: config)
    }

    private func configureCollectionView() {
        collectionView.delegate = self
        collectionView.accessibilityIdentifier = "trips.list"
        view.addSubview(collectionView)
        collectionView.pinEdges(to: view)
        let registration = UICollectionView.CellRegistration<TripCell, TripRow> { cell, _, row in
            cell.configure(with: row)
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { collectionView, indexPath, row in
            collectionView.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: row)
        }
    }

    private func configureEmptyState() {
        emptyState.isHidden = true
        emptyState.actionButton.accessibilityIdentifier = "trips.empty.create"
        emptyState.actionButton.addAction(UIAction { [weak self] _ in self?.router?.showCreateTrip() }, for: .primaryActionTriggered)
        view.addSubview(emptyState)
        emptyState.pinEdges(to: view)
    }

    private func bind() {
        viewModel.$rows
            .combineLatest(viewModel.$isLoaded)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] rows, isLoaded in self?.render(rows: rows, isLoaded: isLoaded) }
            .store(in: &cancellables)
    }

    private func render(rows: [TripRow], isLoaded: Bool) {
        var snapshot = NSDiffableDataSourceSnapshot<Section, TripRow>()
        snapshot.appendSections([.main])
        snapshot.appendItems(rows)
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
        emptyState.isHidden = !(isLoaded && rows.isEmpty)
        collectionView.isHidden = rows.isEmpty
    }

    private func confirmDelete(_ row: TripRow, done: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: L10n.tr("trips.delete.title", row.name),
                                      message: L10n.tr("trips.delete.message"), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L10n.tr("common.cancel"), style: .cancel) { _ in done(false) })
        alert.addAction(UIAlertAction(title: L10n.tr("common.delete"), style: .destructive) { [weak self] _ in
            self?.viewModel.delete(row.id)
            Haptics.success()
            done(true)
        })
        present(alert, animated: true)
    }
}

extension TripsListViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let row = dataSource.itemIdentifier(for: indexPath) else { return }
        router?.showTrip(id: row.id)
    }
}
