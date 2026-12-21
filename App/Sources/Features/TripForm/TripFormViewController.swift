import SplitCore
import UIKit

/// Create / edit a trip: name, emoji, base currency and participants.
final class TripFormViewController: UITableViewController {
    private enum Section: Int, CaseIterable { case details, currency, participants }

    private let viewModel: TripFormViewModel
    private let onSave: (Trip) -> Void
    private lazy var saveButton = UIBarButtonItem(systemItem: .save, primaryAction: UIAction { [weak self] _ in self?.save() })

    init(viewModel: TripFormViewModel, onSave: @escaping (Trip) -> Void) {
        self.viewModel = viewModel
        self.onSave = onSave
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = viewModel.title
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        saveButton.accessibilityIdentifier = "tripForm.save"
        navigationItem.rightBarButtonItem = saveButton
        tableView.register(TextFieldCell.self, forCellReuseIdentifier: TextFieldCell.reuseID)
        tableView.register(EmojiPickerCell.self, forCellReuseIdentifier: EmojiPickerCell.reuseID)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "value")
        tableView.keyboardDismissMode = .interactive
        updateSaveButton()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if viewModel.name.isEmpty, let cell = tableView.cellForRow(at: IndexPath(row: 0, section: 0)) as? TextFieldCell {
            cell.textField.becomeFirstResponder()
        }
    }

    // MARK: - Actions

    private func updateSaveButton() {
        saveButton.isEnabled = viewModel.canSave
        isModalInPresentation = viewModel.canSave
    }

    private func save() {
        view.endEditing(true)
        if let error = viewModel.validate() {
            Haptics.warning()
            let alert = UIAlertController(title: L10n.tr("tripForm.error.title"), message: error.message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: L10n.tr("common.ok"), style: .default))
            present(alert, animated: true)
            return
        }
        Haptics.success()
        onSave(viewModel.makeTrip())
        dismiss(animated: true)
    }

    private func addParticipant() {
        viewModel.addParticipant()
        let indexPath = IndexPath(row: viewModel.participants.count - 1, section: Section.participants.rawValue)
        tableView.performBatchUpdates {
            tableView.insertRows(at: [indexPath], with: .automatic)
        } completion: { [weak self] _ in
            (self?.tableView.cellForRow(at: indexPath) as? TextFieldCell)?.textField.becomeFirstResponder()
        }
    }

    // MARK: - Data source

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .details: 2
        case .currency: 1
        case .participants: viewModel.participants.count + 1
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .details: L10n.tr("tripForm.section.trip")
        case .currency: L10n.tr("tripForm.section.currency")
        case .participants: L10n.tr("tripForm.section.participants")
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .currency: L10n.tr(viewModel.canChangeCurrency ? "tripForm.currency.footer" : "tripForm.currency.locked")
        case .participants: L10n.tr("tripForm.participants.footer")
        case .details: nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section)! {
        case .details where indexPath.row == 0:
            let cell = textCell(indexPath)
            cell.textField.placeholder = L10n.tr("tripForm.name.placeholder")
            cell.textField.text = viewModel.name
            cell.textField.accessibilityIdentifier = "tripForm.name"
            cell.textField.autocapitalizationType = .words
            cell.onChange = { [weak self] in
                self?.viewModel.name = $0
                self?.updateSaveButton()
            }
            return cell
        case .details:
            let cell: EmojiPickerCell = tableView.dequeue(EmojiPickerCell.reuseID, for: indexPath)
            cell.select(viewModel.emoji)
            cell.onSelect = { [weak self] in self?.viewModel.emoji = $0 }
            return cell
        case .currency:
            let cell = tableView.dequeueReusableCell(withIdentifier: "value", for: indexPath)
            var content = UIListContentConfiguration.valueCell()
            content.text = viewModel.currency.localizedName()
            content.secondaryText = viewModel.currency.code
            content.textProperties.color = viewModel.canChangeCurrency ? .label : .secondaryLabel
            cell.contentConfiguration = content
            cell.accessoryType = viewModel.canChangeCurrency ? .disclosureIndicator : .none
            cell.selectionStyle = viewModel.canChangeCurrency ? .default : .none
            cell.accessibilityIdentifier = "tripForm.currency"
            return cell
        case .participants:
            return participantCell(indexPath)
        }
    }

    private func textCell(_ indexPath: IndexPath) -> TextFieldCell {
        tableView.dequeue(TextFieldCell.reuseID, for: indexPath)
    }

    private func participantCell(_ indexPath: IndexPath) -> UITableViewCell {
        guard indexPath.row < viewModel.participants.count else {
            let cell = tableView.dequeueReusableCell(withIdentifier: "value", for: indexPath)
            var content = UIListContentConfiguration.cell()
            content.text = L10n.tr("tripForm.participants.add")
            content.textProperties.color = Theme.Color.accent
            content.image = UIImage(systemName: "plus.circle.fill")
            cell.contentConfiguration = content
            cell.accessoryType = .none
            cell.selectionStyle = .default
            cell.accessibilityIdentifier = "tripForm.addParticipant"
            return cell
        }
        let draft = viewModel.participants[indexPath.row]
        let cell = textCell(indexPath)
        let avatar = AvatarView(diameter: 30)
        avatar.configure(initials: Participant(name: draft.name).initials, colorIndex: indexPath.row)
        cell.setLeading(avatar)
        cell.textField.placeholder = L10n.tr(indexPath.row == 0 ? "tripForm.participants.you" : "tripForm.participants.placeholder")
        cell.textField.text = draft.name
        cell.textField.autocapitalizationType = .words
        cell.textField.returnKeyType = .next
        cell.textField.accessibilityIdentifier = "tripForm.participant.\(indexPath.row)"
        let id = draft.id
        cell.onChange = { [weak self, weak avatar] text in
            guard let self, let index = viewModel.participants.firstIndex(where: { $0.id == id }) else { return }
            viewModel.renameParticipant(at: index, to: text)
            avatar?.configure(initials: Participant(name: text).initials, colorIndex: index)
        }
        cell.onReturn = { [weak self] in
            guard let self, let index = viewModel.participants.firstIndex(where: { $0.id == id }) else { return }
            if index == viewModel.participants.count - 1 {
                addParticipant()
            } else {
                let next = IndexPath(row: index + 1, section: Section.participants.rawValue)
                (tableView.cellForRow(at: next) as? TextFieldCell)?.textField.becomeFirstResponder()
            }
        }
        return cell
    }

    // MARK: - Delegate

    override func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        switch Section(rawValue: indexPath.section)! {
        case .currency: viewModel.canChangeCurrency
        case .participants: indexPath.row == viewModel.participants.count
        case .details: false
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section)! {
        case .currency where viewModel.canChangeCurrency:
            let picker = CurrencyPickerViewController(selected: viewModel.currency) { [weak self] currency in
                self?.viewModel.currency = currency
                self?.tableView.reloadSections([Section.currency.rawValue], with: .none)
            }
            navigationController?.pushViewController(picker, animated: true)
        case .participants where indexPath.row == viewModel.participants.count:
            addParticipant()
        default:
            break
        }
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath)
        -> UISwipeActionsConfiguration? {
        guard indexPath.section == Section.participants.rawValue, indexPath.row < viewModel.participants.count else { return nil }
        guard viewModel.canRemoveParticipant(at: indexPath.row) else {
            let locked = UIContextualAction(style: .normal, title: L10n.tr("tripForm.participants.inUse")) { _, _, done in
                Haptics.warning()
                done(false)
            }
            return UISwipeActionsConfiguration(actions: [locked])
        }
        let delete = UIContextualAction(style: .destructive, title: L10n.tr("common.delete")) { [weak self] _, _, done in
            self?.view.endEditing(true)
            self?.viewModel.removeParticipant(at: indexPath.row)
            tableView.deleteRows(at: [indexPath], with: .automatic)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [delete])
    }
}
