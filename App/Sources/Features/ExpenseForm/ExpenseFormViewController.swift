import Combine
import SplitCore
import UIKit

final class ExpenseFormViewController: UITableViewController {
    private enum Section: Int, CaseIterable { case amount, details, split, note, delete }
    private enum DetailRow: Int, CaseIterable { case title, category, payer, date }

    private let viewModel: ExpenseFormViewModel
    private let onSave: (Expense) -> Void
    private let onDelete: (UUID) -> Void
    private lazy var splitFooter = SplitFooterView()
    private var cancellables = Set<AnyCancellable>()
    private var rateTask: Task<Void, Never>?

    init(viewModel: ExpenseFormViewModel, onSave: @escaping (Expense) -> Void, onDelete: @escaping (UUID) -> Void) {
        self.viewModel = viewModel
        self.onSave = onSave
        self.onDelete = onDelete
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.tr(viewModel.isEditing ? "expenseForm.edit.title" : "expenseForm.new.title")
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        let save = UIBarButtonItem(systemItem: .save, primaryAction: UIAction { [weak self] _ in self?.save() })
        save.accessibilityIdentifier = "expenseForm.save"
        navigationItem.rightBarButtonItem = save
        isModalInPresentation = true
        tableView.keyboardDismissMode = .interactive
        [(AmountCell.self, AmountCell.reuseID), (RateCell.self, RateCell.reuseID), (MenuCell.self, MenuCell.reuseID),
         (DateCell.self, DateCell.reuseID), (SegmentCell.self, SegmentCell.reuseID),
         (SplitParticipantCell.self, SplitParticipantCell.reuseID), (TextFieldCell.self, TextFieldCell.reuseID),
         (UITableViewCell.self, "plain")].forEach { tableView.register($0.0, forCellReuseIdentifier: $0.1) }
        refreshDerived()
        viewModel.$rateState
            .dropFirst()
            .sink { [weak self] _ in
                // @Published emits before the value is stored; hop to the next runloop turn to read the new state.
                DispatchQueue.main.async { self?.updateRateCell() }
            }
            .store(in: &cancellables)
        if viewModel.shouldAutoLoadRate { loadRate(force: false) }
    }

    deinit {
        rateTask?.cancel()
    }

    private func loadRate(force: Bool) {
        rateTask?.cancel()
        rateTask = Task { [weak self] in await self?.viewModel.loadRate(force: force) }
    }

    private func updateRateCell() {
        guard let cell = tableView.cellForRow(at: IndexPath(row: 1, section: Section.amount.rawValue)) as? RateCell else { return }
        cell.apply(viewModel.rateState, rateText: viewModel.rateText)
        refreshDerived()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !viewModel.isEditing, let cell = tableView.cellForRow(at: IndexPath(row: 0, section: 0)) as? AmountCell {
            cell.textField.becomeFirstResponder()
        }
    }

    // MARK: - Live updates (no reloads while typing, so the keyboard never jumps)

    private func refreshDerived() {
        if let rateCell = tableView.cellForRow(at: IndexPath(row: 1, section: Section.amount.rawValue)) as? RateCell {
            rateCell.setConverted(viewModel.convertedAmount.map { MoneyFormatter.string($0, viewModel.trip.baseCurrency) })
        }
        let shares = Dictionary(uniqueKeysWithValues: viewModel.participantShares.map { ($0.participant.id, $0) })
        for case let cell as SplitParticipantCell in tableView.visibleCells {
            guard let id = cell.participantID, let item = shares[id] else { continue }
            cell.updateShare(item, method: viewModel.method, currency: viewModel.currency)
        }
        splitFooter.configure(text: viewModel.splitStatus, isValid: viewModel.amount == nil || viewModel.isSplitValid)
    }

    private func reloadSplit() {
        UIView.performWithoutAnimation {
            tableView.reloadSections([Section.split.rawValue], with: .none)
        }
        refreshDerived()
    }

    // MARK: - Actions

    private func save() {
        view.endEditing(true)
        if let error = viewModel.validate() {
            Haptics.warning()
            let alert = UIAlertController(title: L10n.tr("expenseForm.error.title"), message: error.message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.tr("common.ok"), style: .default))
            present(alert, animated: true)
            return
        }
        Haptics.success()
        onSave(viewModel.makeExpense())
        dismiss(animated: true)
    }

    private func confirmDelete(from cell: UITableViewCell?) {
        guard let id = viewModel.existing?.id else { return }
        confirmDestructive(title: L10n.tr("expenseForm.delete.confirm"), message: nil, action: L10n.tr("common.delete"),
                           sourceItem: cell) { [weak self] in
            self?.onDelete(id)
            self?.dismiss(animated: true)
        }
    }

    private func pickCurrency() {
        view.endEditing(true)
        let picker = CurrencyPickerViewController(selected: viewModel.currency) { [weak self] currency in
            guard let self else { return }
            viewModel.setCurrency(currency)
            tableView.reloadSections([Section.amount.rawValue, Section.split.rawValue], with: .none)
            refreshDerived()
            if viewModel.shouldAutoLoadRate { loadRate(force: false) }
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    // MARK: - Data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        viewModel.isEditing ? Section.allCases.count : Section.allCases.count - 1
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .amount: viewModel.isForeignCurrency ? 2 : 1
        case .details: DetailRow.allCases.count
        case .split: viewModel.trip.participants.count + 1
        case .note, .delete: 1
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .split: L10n.tr("expenseForm.section.split")
        case .note: L10n.tr("expenseForm.section.note")
        default: nil
        }
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        section == Section.split.rawValue ? splitFooter : nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section)! {
        case .amount where indexPath.row == 0: amountCell(indexPath)
        case .amount: rateCell(indexPath)
        case .details: detailCell(indexPath)
        case .split: splitCell(indexPath)
        case .note: noteCell(indexPath)
        case .delete: deleteCell(indexPath)
        }
    }

    private func amountCell(_ indexPath: IndexPath) -> UITableViewCell {
        let cell: AmountCell = tableView.dequeue(AmountCell.reuseID, for: indexPath)
        cell.configure(amountText: viewModel.amountText, currency: viewModel.currency)
        cell.onChange = { [weak self] in
            self?.viewModel.amountText = $0
            self?.refreshDerived()
        }
        // Same identifier => the action is replaced, not duplicated, when the cell is reused.
        cell.currencyButton.addAction(UIAction(identifier: .init("pickCurrency")) { [weak self] _ in self?.pickCurrency() },
                                      for: .primaryActionTriggered)
        return cell
    }

    private func rateCell(_ indexPath: IndexPath) -> UITableViewCell {
        let cell: RateCell = tableView.dequeue(RateCell.reuseID, for: indexPath)
        cell.configure(from: viewModel.currency, to: viewModel.trip.baseCurrency, rateText: viewModel.rateText)
        cell.setConverted(viewModel.convertedAmount.map { MoneyFormatter.string($0, viewModel.trip.baseCurrency) })
        cell.apply(viewModel.rateState, rateText: viewModel.rateText)
        cell.onChange = { [weak self] in
            self?.viewModel.userEditedRate($0)
            self?.refreshDerived()
        }
        cell.onRefresh = { [weak self] in
            Haptics.selection()
            self?.view.endEditing(true)
            self?.loadRate(force: true)
        }
        return cell
    }

    private func detailCell(_ indexPath: IndexPath) -> UITableViewCell {
        switch DetailRow(rawValue: indexPath.row)! {
        case .title:
            let cell: TextFieldCell = tableView.dequeue(TextFieldCell.reuseID, for: indexPath)
            cell.textField.placeholder = L10n.tr("expenseForm.title.placeholder")
            cell.textField.text = viewModel.title
            cell.textField.accessibilityIdentifier = "expenseForm.title"
            cell.onChange = { [weak self] in self?.viewModel.title = $0 }
            return cell
        case .category:
            let cell: MenuCell = tableView.dequeue(MenuCell.reuseID, for: indexPath)
            let actions = ExpenseCategory.allCases.map { category in
                UIAction(title: category.title, image: UIImage(systemName: category.symbolName),
                         state: category == viewModel.category ? .on : .off) { [weak self] _ in
                    self?.viewModel.category = category
                    self?.tableView.reloadRows(at: [indexPath], with: .none)
                }
            }
            let category = viewModel.category
            cell.configure(title: L10n.tr("expenseForm.category"), value: category.title,
                           image: UIImage(systemName: category.symbolName)?.withTintColor(category.color, renderingMode: .alwaysOriginal),
                           menu: UIMenu(children: actions))
            cell.button.accessibilityIdentifier = "expenseForm.category"
            return cell
        case .payer:
            let cell: MenuCell = tableView.dequeue(MenuCell.reuseID, for: indexPath)
            let actions = viewModel.trip.participants.map { person in
                UIAction(title: person.name, state: person.id == viewModel.payerID ? .on : .off) { [weak self] _ in
                    self?.viewModel.payerID = person.id
                    self?.tableView.reloadRows(at: [indexPath], with: .none)
                }
            }
            let payer = viewModel.trip.participant(viewModel.payerID)?.name ?? "—"
            cell.configure(title: L10n.tr("expenseForm.paidBy"), value: payer, image: nil, menu: UIMenu(children: actions))
            cell.button.accessibilityIdentifier = "expenseForm.payer"
            return cell
        case .date:
            let cell: DateCell = tableView.dequeue(DateCell.reuseID, for: indexPath)
            cell.picker.date = viewModel.date
            cell.picker.addAction(UIAction(identifier: .init("dateChanged")) { [weak self, weak cell] _ in
                if let date = cell?.picker.date { self?.viewModel.date = date }
            }, for: .valueChanged)
            return cell
        }
    }

    private func splitCell(_ indexPath: IndexPath) -> UITableViewCell {
        guard indexPath.row > 0 else {
            let cell: SegmentCell = tableView.dequeue(SegmentCell.reuseID, for: indexPath)
            let methods = SplitMethod.allCases
            cell.control.removeAllSegments()
            for (index, method) in methods.enumerated() {
                cell.control.insertSegment(action: UIAction(title: method.title) { [weak self] _ in
                    Haptics.selection()
                    self?.view.endEditing(true)
                    self?.viewModel.setMethod(method)
                    self?.reloadSplit()
                }, at: index, animated: false)
            }
            cell.control.selectedSegmentIndex = methods.firstIndex(of: viewModel.method) ?? 0
            return cell
        }
        let cell: SplitParticipantCell = tableView.dequeue(SplitParticipantCell.reuseID, for: indexPath)
        let item = viewModel.participantShares[indexPath.row - 1]
        cell.configure(item, method: viewModel.method, currency: viewModel.currency)
        let id = item.participant.id
        cell.onValueChange = { [weak self] text in
            self?.viewModel.setValue(text, for: id)
            self?.refreshDerived()
        }
        return cell
    }

    private func noteCell(_ indexPath: IndexPath) -> UITableViewCell {
        let cell: TextFieldCell = tableView.dequeue(TextFieldCell.reuseID, for: indexPath)
        cell.textField.placeholder = L10n.tr("expenseForm.note.placeholder")
        cell.textField.text = viewModel.note
        cell.textField.accessibilityIdentifier = "expenseForm.note"
        cell.onChange = { [weak self] in self?.viewModel.note = $0 }
        return cell
    }

    private func deleteCell(_ indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "plain", for: indexPath)
        var content = UIListContentConfiguration.cell()
        content.text = L10n.tr("expenseForm.delete")
        content.textProperties.color = .systemRed
        content.textProperties.alignment = .center
        cell.contentConfiguration = content
        cell.accessibilityIdentifier = "expenseForm.delete"
        return cell
    }

    // MARK: - Delegate

    override func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        switch Section(rawValue: indexPath.section)! {
        case .split: indexPath.row > 0 && viewModel.method == .equal
        case .delete: true
        default: false
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section)! {
        case .split where indexPath.row > 0 && viewModel.method == .equal:
            Haptics.selection()
            viewModel.toggle(viewModel.trip.participants[indexPath.row - 1].id)
            if let cell = tableView.cellForRow(at: indexPath) as? SplitParticipantCell {
                cell.configure(viewModel.participantShares[indexPath.row - 1], method: .equal, currency: viewModel.currency)
            }
            refreshDerived()
        case .delete:
            confirmDelete(from: tableView.cellForRow(at: indexPath))
        default:
            break
        }
    }
}

/// Footer showing the split status; turns red when the split doesn't add up.
private final class SplitFooterView: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.accessibilityIdentifier = "expenseForm.splitStatus"
        addSubviews(label)
        label.pinEdges(to: self, insets: UIEdgeInsets(top: 6, left: 20, bottom: 6, right: 20))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(text: String, isValid: Bool) {
        label.text = text
        label.textColor = isValid ? Theme.Color.secondaryText : Theme.Color.negative
    }
}

extension SplitMethod {
    var title: String { L10n.tr("split.\(rawValue)") }
}
