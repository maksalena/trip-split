import Combine
import SplitCore
import UIKit

final class BalancesViewController: UIViewController {
    private enum Section: Int, Hashable { case balances, transfers, payments }
    private enum Item: Hashable {
        case balance(BalanceRow)
        case transfer(TransferRow)
        case allSettled
        case payment(PaymentRow)
    }

    private let viewModel: BalancesViewModel
    private var cancellables = Set<AnyCancellable>()
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private var dataSource: UICollectionViewDiffableDataSource<Section, Item>!

    init(viewModel: BalancesViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.tr("balances.title")
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Theme.Color.background
        let share = UIBarButtonItem(systemItem: .action, primaryAction: UIAction { [weak self] _ in self?.shareSummary() })
        share.accessibilityLabel = L10n.tr("balances.share")
        share.accessibilityIdentifier = "balances.share"
        navigationItem.rightBarButtonItem = share
        configureCollectionView()
        bind()
    }

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { [weak self] index, environment in
            var config = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
            config.backgroundColor = Theme.Color.background
            config.headerMode = .supplementary
            if self?.dataSource?.sectionIdentifier(for: index) == .transfers {
                config.footerMode = .supplementary
            }
            config.trailingSwipeActionsConfigurationProvider = { [weak self] indexPath in
                guard let self, case .payment(let payment) = dataSource.itemIdentifier(for: indexPath) else { return nil }
                let undo = UIContextualAction(style: .destructive, title: L10n.tr("balances.undo")) { [weak self] _, _, done in
                    self?.viewModel.deletePayment(payment.id)
                    done(true)
                }
                undo.image = UIImage(systemName: "arrow.uturn.backward")
                return UISwipeActionsConfiguration(actions: [undo])
            }
            return NSCollectionLayoutSection.list(using: config, layoutEnvironment: environment)
        }
    }

    private func configureCollectionView() {
        view.addSubview(collectionView)
        collectionView.pinEdges(to: view)
        collectionView.allowsSelection = false
        collectionView.accessibilityIdentifier = "balances.list"
        let balanceRegistration = UICollectionView.CellRegistration<BalanceCell, BalanceRow> { cell, _, row in
            cell.configure(with: row)
        }
        let transferRegistration = UICollectionView.CellRegistration<TransferCell, TransferRow> { [weak self] cell, _, row in
            cell.configure(with: row)
            cell.onPay = { self?.confirmPayment(row, sourceView: cell.payButton) }
        }
        let settledRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, Item> { cell, _, _ in
            var content = UIListContentConfiguration.cell()
            content.text = L10n.tr("balances.allSettled")
            content.image = UIImage(systemName: "checkmark.seal.fill")
            content.imageProperties.tintColor = Theme.Color.positive
            content.textProperties.font = Theme.Font.rounded(.body, weight: .medium)
            cell.contentConfiguration = content
            cell.accessibilityIdentifier = "balances.allSettled"
        }
        let paymentRegistration = UICollectionView.CellRegistration<UICollectionViewListCell, PaymentRow> { cell, _, row in
            var content = UIListContentConfiguration.subtitleCell()
            content.text = row.title
            content.secondaryText = row.subtitle
            content.secondaryTextProperties.color = Theme.Color.secondaryText
            content.image = UIImage(systemName: "checkmark.circle.fill")
            content.imageProperties.tintColor = Theme.Color.positive
            cell.contentConfiguration = content
            cell.accessories = [.label(text: row.amount, options: .init(isHidden: false, reservedLayoutWidth: .actual,
                                                                        tintColor: .label,
                                                                        font: Theme.Font.monospacedDigits(.body, weight: .regular)))]
            cell.accessibilityIdentifier = "payment.\(row.title)"
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { collectionView, indexPath, item in
            switch item {
            case .balance(let row):
                collectionView.dequeueConfiguredReusableCell(using: balanceRegistration, for: indexPath, item: row)
            case .transfer(let row):
                collectionView.dequeueConfiguredReusableCell(using: transferRegistration, for: indexPath, item: row)
            case .allSettled:
                collectionView.dequeueConfiguredReusableCell(using: settledRegistration, for: indexPath, item: item)
            case .payment(let row):
                collectionView.dequeueConfiguredReusableCell(using: paymentRegistration, for: indexPath, item: row)
            }
        }
        configureSupplementaryViews()
    }

    private func configureSupplementaryViews() {
        let header = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] view, _, indexPath in
            var content = UIListContentConfiguration.groupedHeader()
            switch self?.dataSource.sectionIdentifier(for: indexPath.section) {
            case .balances: content.text = L10n.tr("balances.section.balances")
            case .transfers: content.text = L10n.tr("balances.section.transfers")
            case .payments: content.text = L10n.tr("balances.section.payments")
            case nil: break
            }
            content.textProperties.font = Theme.Font.rounded(.subheadline, weight: .semibold)
            content.textProperties.color = Theme.Color.secondaryText
            view.contentConfiguration = content
        }
        let footer = UICollectionView.SupplementaryRegistration<UICollectionViewListCell>(
            elementKind: UICollectionView.elementKindSectionFooter
        ) { view, _, _ in
            var content = UIListContentConfiguration.groupedFooter()
            content.text = L10n.tr("balances.transfers.footer")
            view.contentConfiguration = content
        }
        dataSource.supplementaryViewProvider = { collectionView, kind, indexPath in
            kind == UICollectionView.elementKindSectionHeader
                ? collectionView.dequeueConfiguredReusableSupplementary(using: header, for: indexPath)
                : collectionView.dequeueConfiguredReusableSupplementary(using: footer, for: indexPath)
        }
    }

    private func bind() {
        Publishers.CombineLatest3(viewModel.$balances, viewModel.$transfers, viewModel.$payments)
            .sink { [weak self] balances, transfers, payments in
                self?.render(balances: balances, transfers: transfers, payments: payments)
            }
            .store(in: &cancellables)
        viewModel.$trip
            .filter { $0 == nil }
            .sink { [weak self] _ in self?.navigationController?.popToRootViewController(animated: true) }
            .store(in: &cancellables)
    }

    private func render(balances: [BalanceRow], transfers: [TransferRow], payments: [PaymentRow]) {
        var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
        snapshot.appendSections([.balances, .transfers])
        snapshot.appendItems(balances.map(Item.balance), toSection: .balances)
        snapshot.appendItems(transfers.isEmpty ? [.allSettled] : transfers.map(Item.transfer), toSection: .transfers)
        if !payments.isEmpty {
            snapshot.appendSections([.payments])
            snapshot.appendItems(payments.map(Item.payment), toSection: .payments)
        }
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
    }

    // MARK: - Actions

    private func confirmPayment(_ row: TransferRow, sourceView: UIView) {
        let currency = viewModel.currency
        let alert = UIAlertController(title: L10n.tr("balances.pay.title"),
                                      message: L10n.tr("balances.pay.message", row.from.name, row.to.name),
                                      preferredStyle: .alert)
        alert.addTextField { field in
            field.text = MoneyFormatter.plain(row.amount, currency)
            field.keyboardType = .decimalPad
            field.accessibilityIdentifier = "balances.pay.amount"
            field.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: L10n.tr("common.cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: L10n.tr("balances.pay.confirm"), style: .default) { [weak self, weak alert] _ in
            let text = alert?.textFields?.first?.text ?? ""
            guard let amount = Decimal(userInput: text),
                  self?.viewModel.recordPayment(from: row.from.id, to: row.to.id, amount: amount) == true else {
                Haptics.warning()
                return
            }
            Haptics.success()
        })
        present(alert, animated: true)
    }

    private func shareSummary() {
        let activity = UIActivityViewController(activityItems: [viewModel.shareText()], applicationActivities: nil)
        activity.popoverPresentationController?.sourceItem = navigationItem.rightBarButtonItem
        present(activity, animated: true)
    }
}
