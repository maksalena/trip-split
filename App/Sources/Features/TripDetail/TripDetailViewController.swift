import Combine
import SplitCore
import UIKit

@MainActor
protocol TripDetailRouting: AnyObject {
    func showEditTrip(id: UUID)
    func showAddExpense(tripID: UUID)
    func showEditExpense(tripID: UUID, expenseID: UUID)
    func showBalances(tripID: UUID)
    func showStatistics(tripID: UUID)
    func shareTripFile(tripID: UUID, from item: UIBarButtonItem?)
    func exportCSV(tripID: UUID, from item: UIBarButtonItem?)
    func tripWasDeleted()
}

final class TripDetailViewController: UIViewController {
    private enum Section: Hashable {
        case summary
        case day(Date)
    }

    private enum Item: Hashable {
        case summary(TripSummary)
        case expense(ExpenseRow)
    }

    private let viewModel: TripDetailViewModel
    private weak var router: TripDetailRouting?
    private var cancellables = Set<AnyCancellable>()
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private var dataSource: UICollectionViewDiffableDataSource<Section, Item>!
    private var sectionTitles: [Date: String] = [:]
    private let emptyHint = UILabel()
    private let addButton = UIButton(configuration: .filled())

    init(viewModel: TripDetailViewModel, router: TripDetailRouting) {
        self.viewModel = viewModel
        self.router = router
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.Color.background
        navigationItem.largeTitleDisplayMode = .always
        configureMenu()
        configureCollectionView()
        configureEmptyHint()
        configureAddButton()
        bind()
    }

    // MARK: - Setup

    private func configureMenu() {
        let edit = UIAction(title: L10n.tr("detail.menu.edit"), image: UIImage(systemName: "pencil")) { [weak self] _ in
            guard let self else { return }
            router?.showEditTrip(id: viewModel.tripID)
        }
        let delete = UIAction(title: L10n.tr("detail.menu.delete"), image: UIImage(systemName: "trash"),
                              attributes: .destructive) { [weak self] _ in self?.confirmDeleteTrip() }
        let stats = UIAction(title: L10n.tr("detail.menu.stats"), image: UIImage(systemName: "chart.bar")) { [weak self] _ in
            guard let self else { return }
            router?.showStatistics(tripID: viewModel.tripID)
        }
        let shareFile = UIAction(title: L10n.tr("detail.menu.shareFile"),
                                 image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in
            guard let self else { return }
            router?.shareTripFile(tripID: viewModel.tripID, from: navigationItem.rightBarButtonItem)
        }
        let csv = UIAction(title: L10n.tr("detail.menu.csv"), image: UIImage(systemName: "tablecells")) { [weak self] _ in
            guard let self else { return }
            router?.exportCSV(tripID: viewModel.tripID, from: navigationItem.rightBarButtonItem)
        }
        let menu = UIMenu(children: [
            UIMenu(options: .displayInline, children: [stats, edit]),
            UIMenu(options: .displayInline, children: [shareFile, csv]),
            delete
        ])
        let item = UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: menu)
        item.accessibilityLabel = L10n.tr("common.more")
        item.accessibilityIdentifier = "detail.menu"
        navigationItem.rightBarButtonItem = item
    }

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { [weak self] index, environment in
            var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
            config.backgroundColor = Theme.Color.background
            let isSummary = self?.dataSource?.sectionIdentifier(for: index) == .summary
            config.headerMode = isSummary ? .none : .supplementary
            config.trailingSwipeActionsConfigurationProvider = { [weak self] indexPath in
                self?.swipeActions(for: indexPath)
            }
            let section = NSCollectionLayoutSection.list(using: config, layoutEnvironment: environment)
            if isSummary { section.contentInsets.bottom = Theme.Spacing.small }
            return section
        }
    }

    private func configureCollectionView() {
        collectionView.delegate = self
        collectionView.accessibilityIdentifier = "detail.list"
        view.addSubview(collectionView)
        collectionView.pinEdges(to: view)

        let summaryRegistration = UICollectionView.CellRegistration<TripSummaryCell, TripSummary> { [weak self] cell, _, summary in
            cell.configure(with: summary, hasExpenses: !(self?.viewModel.trip?.expenses.isEmpty ?? true))
            cell.balancesButton.addAction(UIAction(identifier: .init("showBalances")) { [weak self] _ in
                guard let self else { return }
                router?.showBalances(tripID: viewModel.tripID)
            }, for: .primaryActionTriggered)
        }
        let expenseRegistration = UICollectionView.CellRegistration<ExpenseCell, ExpenseRow> { cell, _, row in
            cell.configure(with: row)
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { collectionView, indexPath, item in
            switch item {
            case .summary(let summary):
                collectionView.dequeueConfiguredReusableCell(using: summaryRegistration, for: indexPath, item: summary)
            case .expense(let row):
                collectionView.dequeueConfiguredReusableCell(using: expenseRegistration, for: indexPath, item: row)
            }
        }
        let headerRegistration = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] header, _, indexPath in
            guard let self, case .day(let day) = dataSource.sectionIdentifier(for: indexPath.section) else { return }
            var content = UIListContentConfiguration.groupedHeader()
            content.text = sectionTitles[day]
            content.textProperties.font = Theme.Font.rounded(.subheadline, weight: .semibold)
            content.textProperties.color = Theme.Color.secondaryText
            header.contentConfiguration = content
        }
        dataSource.supplementaryViewProvider = { collectionView, _, indexPath in
            collectionView.dequeueConfiguredReusableSupplementary(using: headerRegistration, for: indexPath)
        }
    }

    private func configureEmptyHint() {
        emptyHint.text = L10n.tr("detail.empty")
        emptyHint.font = .preferredFont(forTextStyle: .subheadline)
        emptyHint.adjustsFontForContentSizeCategory = true
        emptyHint.textColor = Theme.Color.secondaryText
        emptyHint.textAlignment = .center
        emptyHint.numberOfLines = 0
        emptyHint.isHidden = true
        view.addSubviews(emptyHint)
        NSLayoutConstraint.activate([
            emptyHint.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor, constant: Theme.Spacing.large),
            emptyHint.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor, constant: -Theme.Spacing.large),
            emptyHint.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -96)
        ])
    }

    private func configureAddButton() {
        addButton.configuration?.title = L10n.tr("detail.addExpense")
        addButton.configuration?.image = UIImage(systemName: "plus")
        addButton.configuration?.imagePadding = Theme.Spacing.small
        addButton.configuration?.cornerStyle = .capsule
        addButton.configuration?.buttonSize = .large
        addButton.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
            var attributes = $0
            attributes.font = Theme.Font.rounded(.headline, weight: .semibold)
            return attributes
        }
        addButton.layer.shadowColor = UIColor.black.cgColor
        addButton.layer.shadowOpacity = 0.15
        addButton.layer.shadowRadius = 12
        addButton.layer.shadowOffset = CGSize(width: 0, height: 4)
        addButton.accessibilityIdentifier = "detail.addExpense"
        // A floating control must not cover the screen at huge text sizes; long-press shows the
        // Large Content Viewer instead (Apple's pattern for bars and floating buttons).
        addButton.maximumContentSizeCategory = .accessibilityMedium
        addButton.showsLargeContentViewer = true
        addButton.largeContentTitle = L10n.tr("detail.addExpense")
        addButton.largeContentImage = UIImage(systemName: "plus")
        addButton.addInteraction(UILargeContentViewerInteraction())
        addButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            router?.showAddExpense(tripID: viewModel.tripID)
        }, for: .primaryActionTriggered)
        view.addSubviews(addButton)
        NSLayoutConstraint.activate([
            addButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            addButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -Theme.Spacing.small)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Keep the last row reachable above the floating button whatever its height.
        let inset = addButton.bounds.height + Theme.Spacing.large
        if collectionView.contentInset.bottom != inset {
            collectionView.contentInset.bottom = inset
            collectionView.verticalScrollIndicatorInsets.bottom = inset
        }
    }

    private func bind() {
        viewModel.$trip
            .sink { [weak self] trip in
                guard let self else { return }
                guard let trip else {
                    router?.tripWasDeleted()
                    return
                }
                title = "\(trip.emoji) \(trip.name)"
            }
            .store(in: &cancellables)

        viewModel.$summary.combineLatest(viewModel.$sections)
            .sink { [weak self] summary, sections in self?.render(summary: summary, sections: sections) }
            .store(in: &cancellables)
    }

    private func render(summary: TripSummary?, sections: [ExpenseDaySection]) {
        var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
        if let summary {
            snapshot.appendSections([.summary])
            snapshot.appendItems([.summary(summary)])
        }
        sectionTitles = [:]
        for section in sections {
            sectionTitles[section.day] = section.title
            snapshot.appendSections([.day(section.day)])
            snapshot.appendItems(section.rows.map(Item.expense))
        }
        // Headers depend on titles that may change (e.g. "Today" -> weekday) without identity changes.
        snapshot.reloadSections(snapshot.sectionIdentifiers.filter { $0 != .summary })
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
        emptyHint.isHidden = !sections.isEmpty
    }

    // MARK: - Actions

    private func swipeActions(for indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard case .expense(let row) = dataSource.itemIdentifier(for: indexPath) else { return nil }
        let delete = UIContextualAction(style: .destructive, title: L10n.tr("common.delete")) { [weak self] _, _, done in
            self?.viewModel.deleteExpense(row.id)
            Haptics.success()
            done(true)
        }
        delete.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [delete])
    }

    private func confirmDeleteTrip() {
        let name = viewModel.trip?.name ?? ""
        confirmDestructive(title: L10n.tr("trips.delete.title", name), message: L10n.tr("trips.delete.message"),
                           action: L10n.tr("common.delete"), sourceItem: navigationItem.rightBarButtonItem) { [weak self] in
            self?.viewModel.deleteTrip()
        }
    }
}

extension TripDetailViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, shouldHighlightItemAt indexPath: IndexPath) -> Bool {
        if case .expense = dataSource.itemIdentifier(for: indexPath) { return true }
        return false
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard case .expense(let row) = dataSource.itemIdentifier(for: indexPath) else { return }
        router?.showEditExpense(tripID: viewModel.tripID, expenseID: row.id)
    }
}
