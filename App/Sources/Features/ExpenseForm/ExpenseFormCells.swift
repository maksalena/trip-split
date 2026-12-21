import SplitCore
import UIKit

/// Toolbar with a Done button for number pads, which have no return key.
@MainActor
enum KeyboardToolbar {
    static func make(target view: UIView) -> UIToolbar {
        let toolbar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        toolbar.items = [
            UIBarButtonItem(systemItem: .flexibleSpace),
            UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak view] _ in view?.endEditing(true) })
        ]
        toolbar.sizeToFit()
        return toolbar
    }
}

/// Large amount input with a currency button.
final class AmountCell: UITableViewCell {
    static let reuseID = "AmountCell"
    let textField = UITextField()
    let currencyButton = UIButton(configuration: .tinted())
    var onChange: ((String) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        textField.font = Theme.Font.monospacedDigits(.largeTitle, weight: .bold)
        textField.adjustsFontForContentSizeCategory = true
        textField.adjustsFontSizeToFitWidth = true
        textField.minimumFontSize = 20
        textField.keyboardType = .decimalPad
        textField.placeholder = "0"
        textField.accessibilityIdentifier = "expenseForm.amount"
        textField.accessibilityLabel = L10n.tr("expenseForm.amount")
        textField.inputAccessoryView = KeyboardToolbar.make(target: contentView)
        textField.addAction(UIAction { [weak self] _ in self?.onChange?(self?.textField.text ?? "") }, for: .editingChanged)
        currencyButton.configuration?.cornerStyle = .capsule
        currencyButton.configuration?.image = UIImage(systemName: "chevron.down",
                                                      withConfiguration: UIImage.SymbolConfiguration(scale: .small))
        currencyButton.configuration?.imagePlacement = .trailing
        currencyButton.configuration?.imagePadding = 4
        currencyButton.accessibilityIdentifier = "expenseForm.currency"
        currencyButton.setContentHuggingPriority(.required, for: .horizontal)
        currencyButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [textField, currencyButton])
        stack.spacing = Theme.Spacing.small
        stack.alignment = .center
        contentView.addSubviews(stack)
        stack.pinEdges(to: contentView, insets: UIEdgeInsets(top: 14, left: 20, bottom: 14, right: 16))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(amountText: String, currency: Currency) {
        textField.text = amountText
        currencyButton.configuration?.title = currency.code
        currencyButton.accessibilityLabel = L10n.tr("expenseForm.currency", currency.localizedName())
    }
}

/// "1 USD = [0.92] EUR  ≈ €110.40"
final class RateCell: UITableViewCell {
    static let reuseID = "RateCell"
    let textField = UITextField()
    private let prefixLabel = UILabel()
    private let suffixLabel = UILabel()
    private let convertedLabel = UILabel()
    private let infoLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    let refreshButton = UIButton(configuration: .plain())
    var onChange: ((String) -> Void)?
    var onRefresh: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        [prefixLabel, suffixLabel].forEach {
            $0.font = .preferredFont(forTextStyle: .body)
            $0.adjustsFontForContentSizeCategory = true
            $0.setContentHuggingPriority(.required, for: .horizontal)
        }
        textField.font = Theme.Font.monospacedDigits(.body, weight: .medium)
        textField.keyboardType = .decimalPad
        textField.placeholder = "0.00"
        textField.textColor = Theme.Color.accent
        textField.accessibilityIdentifier = "expenseForm.rate"
        textField.accessibilityLabel = L10n.tr("expenseForm.rate")
        textField.inputAccessoryView = KeyboardToolbar.make(target: contentView)
        textField.addAction(UIAction { [weak self] _ in self?.onChange?(self?.textField.text ?? "") }, for: .editingChanged)
        textField.widthAnchor.constraint(greaterThanOrEqualToConstant: 56).isActive = true
        textField.setContentHuggingPriority(.required, for: .horizontal)
        convertedLabel.font = Theme.Font.monospacedDigits(.subheadline, weight: .regular)
        convertedLabel.textColor = Theme.Color.secondaryText
        convertedLabel.adjustsFontForContentSizeCategory = true
        convertedLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        convertedLabel.accessibilityIdentifier = "expenseForm.converted"
        refreshButton.configuration?.image = UIImage(systemName: "arrow.clockwise")
        refreshButton.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)
        refreshButton.accessibilityLabel = L10n.tr("expenseForm.rate.refresh")
        refreshButton.accessibilityIdentifier = "expenseForm.rate.refresh"
        refreshButton.addAction(UIAction { [weak self] _ in self?.onRefresh?() }, for: .primaryActionTriggered)
        spinner.hidesWhenStopped = true
        infoLabel.font = .preferredFont(forTextStyle: .caption1)
        infoLabel.adjustsFontForContentSizeCategory = true
        infoLabel.textColor = Theme.Color.secondaryText
        infoLabel.numberOfLines = 0
        infoLabel.accessibilityIdentifier = "expenseForm.rate.info"
        let row = UIStackView(arrangedSubviews: [prefixLabel, textField, suffixLabel, UIView(), convertedLabel, spinner, refreshButton])
        row.spacing = 6
        row.alignment = .center
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: 32).isActive = true
        let column = UIStackView(arrangedSubviews: [row, infoLabel])
        column.axis = .vertical
        column.spacing = 2
        contentView.addSubviews(column)
        column.pinEdges(to: contentView, insets: UIEdgeInsets(top: 10, left: 20, bottom: 10, right: 12))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(from: Currency, to base: Currency, rateText: String) {
        prefixLabel.text = "1 \(from.code) ="
        suffixLabel.text = base.code
        textField.text = rateText
    }

    func setConverted(_ text: String?) {
        convertedLabel.text = text.map { "≈ \($0)" }
    }

    func apply(_ state: ExpenseFormViewModel.RateState, rateText: String) {
        if !textField.isFirstResponder { textField.text = rateText }
        switch state {
        case .idle:
            infoLabel.text = nil
            spinner.stopAnimating()
        case .loading:
            infoLabel.text = L10n.tr("rate.loading")
            infoLabel.textColor = Theme.Color.secondaryText
            spinner.startAnimating()
        case .loaded(let info):
            infoLabel.text = info
            infoLabel.textColor = Theme.Color.secondaryText
            spinner.stopAnimating()
        case .failed(let message):
            infoLabel.text = message
            infoLabel.textColor = Theme.Color.negative
            spinner.stopAnimating()
        }
        infoLabel.isHidden = infoLabel.text == nil
        refreshButton.isHidden = spinner.isAnimating
    }
}

/// Title + pull-down button (category, payer).
final class MenuCell: UITableViewCell {
    static let reuseID = "MenuCell"
    let button = UIButton(configuration: .plain())
    private let titleLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        titleLabel.font = .preferredFont(forTextStyle: .body)
        titleLabel.adjustsFontForContentSizeCategory = true
        button.showsMenuAsPrimaryAction = true
        button.configuration?.imagePlacement = .leading
        button.configuration?.imagePadding = 6
        button.configuration?.contentInsets = .zero
        button.configuration?.indicator = .popup
        button.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        contentView.addSubviews(titleLabel, button)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            button.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            button.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: Theme.Spacing.small),
            button.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            button.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 32)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(title: String, value: String, image: UIImage?, menu: UIMenu) {
        titleLabel.text = title
        button.configuration?.title = value
        button.configuration?.image = image
        button.menu = menu
        button.accessibilityLabel = "\(title): \(value)"
    }
}

final class DateCell: UITableViewCell {
    static let reuseID = "DateCell"
    let picker = UIDatePicker()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        var content = UIListContentConfiguration.cell()
        content.text = L10n.tr("expenseForm.date")
        contentConfiguration = content
        picker.datePickerMode = .date
        picker.preferredDatePickerStyle = .compact
        contentView.addSubviews(picker)
        NSLayoutConstraint.activate([
            picker.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            picker.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

final class SegmentCell: UITableViewCell {
    static let reuseID = "SegmentCell"
    let control = UISegmentedControl()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        control.accessibilityIdentifier = "expenseForm.method"
        contentView.addSubviews(control)
        control.pinEdges(to: contentView, insets: UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// One participant inside the split: checkmark (equal) or value field (exact / % / shares) + resulting share.
final class SplitParticipantCell: UITableViewCell {
    static let reuseID = "SplitParticipantCell"
    private(set) var participantID: UUID?
    let valueField = UITextField()
    var onValueChange: ((String) -> Void)?
    private let avatar = AvatarView(diameter: 32)
    private let nameLabel = UILabel()
    private let shareLabel = UILabel()
    private let suffixLabel = UILabel()
    private let fieldContainer = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        nameLabel.font = .preferredFont(forTextStyle: .body)
        nameLabel.adjustsFontForContentSizeCategory = true
        shareLabel.font = Theme.Font.monospacedDigits(.footnote, weight: .regular)
        shareLabel.textColor = Theme.Color.secondaryText
        shareLabel.adjustsFontForContentSizeCategory = true
        valueField.font = Theme.Font.monospacedDigits(.body, weight: .medium)
        valueField.textAlignment = .right
        valueField.keyboardType = .decimalPad
        valueField.placeholder = "0"
        valueField.borderStyle = .none
        valueField.backgroundColor = .tertiarySystemFill
        valueField.layer.cornerRadius = 8
        valueField.inputAccessoryView = KeyboardToolbar.make(target: contentView)
        valueField.addAction(UIAction { [weak self] _ in self?.onValueChange?(self?.valueField.text ?? "") }, for: .editingChanged)
        let padding = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
        valueField.rightView = padding
        valueField.rightViewMode = .always
        NSLayoutConstraint.activate([
            valueField.widthAnchor.constraint(equalToConstant: 92),
            valueField.heightAnchor.constraint(equalToConstant: 34)
        ])
        suffixLabel.font = .preferredFont(forTextStyle: .body)
        suffixLabel.textColor = Theme.Color.secondaryText
        fieldContainer.addArrangedSubview(valueField)
        fieldContainer.addArrangedSubview(suffixLabel)
        fieldContainer.spacing = 6
        fieldContainer.alignment = .center

        let text = UIStackView(arrangedSubviews: [nameLabel, shareLabel])
        text.axis = .vertical
        text.spacing = 1
        let row = UIStackView(arrangedSubviews: [avatar, text, fieldContainer])
        row.spacing = 12
        row.alignment = .center
        contentView.addSubviews(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func prepareForReuse() {
        super.prepareForReuse()
        onValueChange = nil
    }

    func configure(_ item: ExpenseFormViewModel.ParticipantShare, method: SplitMethod, currency: Currency) {
        participantID = item.participant.id
        avatar.configure(initials: item.participant.initials, colorIndex: item.colorIndex)
        nameLabel.text = item.participant.name
        let usesField = method != .equal
        fieldContainer.isHidden = !usesField
        accessoryType = !usesField && item.isIncluded ? .checkmark : .none
        selectionStyle = usesField ? .none : .default
        if valueField.text != item.valueText, !valueField.isFirstResponder { valueField.text = item.valueText }
        switch method {
        case .percentage: suffixLabel.text = "%"
        case .shares: suffixLabel.text = "×"
        case .exact: suffixLabel.text = currency.code
        case .equal: suffixLabel.text = nil
        }
        valueField.accessibilityIdentifier = "split.value.\(item.participant.name)"
        valueField.accessibilityLabel = item.participant.name
        accessibilityIdentifier = "split.row.\(item.participant.name)"
        updateShare(item, method: method, currency: currency)
    }

    func updateShare(_ item: ExpenseFormViewModel.ParticipantShare, method: SplitMethod, currency: Currency) {
        let active = method == .equal ? item.isIncluded : (Decimal(userInput: item.valueText) ?? 0) > 0
        nameLabel.textColor = active ? .label : .secondaryLabel
        avatar.alpha = active ? 1 : 0.4
        if let share = item.share, share > 0 {
            shareLabel.text = MoneyFormatter.string(share, currency)
            shareLabel.isHidden = false
        } else {
            shareLabel.text = method == .equal && !item.isIncluded ? L10n.tr("expenseForm.notIncluded") : nil
            shareLabel.isHidden = shareLabel.text == nil
        }
        if method == .equal {
            accessibilityTraits = item.isIncluded ? [.button, .selected] : .button
        }
    }
}
