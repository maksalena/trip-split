import UIKit

/// Table cell hosting a single text field; reports edits through `onChange`.
final class TextFieldCell: UITableViewCell, UITextFieldDelegate {
    static let reuseID = "TextFieldCell"
    let textField = UITextField()
    var onChange: ((String) -> Void)?
    var onReturn: (() -> Void)?
    private let leadingView = UIStackView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        textField.font = .preferredFont(forTextStyle: .body)
        textField.adjustsFontForContentSizeCategory = true
        textField.clearButtonMode = .whileEditing
        textField.returnKeyType = .done
        textField.delegate = self
        textField.addAction(UIAction { [weak self] _ in
            self?.onChange?(self?.textField.text ?? "")
        }, for: .editingChanged)
        leadingView.spacing = Theme.Spacing.medium - 4
        leadingView.alignment = .center
        leadingView.addArrangedSubview(textField)
        contentView.addSubviews(leadingView)
        NSLayoutConstraint.activate([
            leadingView.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            leadingView.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            leadingView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            leadingView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            leadingView.heightAnchor.constraint(greaterThanOrEqualToConstant: 40)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func prepareForReuse() {
        super.prepareForReuse()
        onChange = nil
        onReturn = nil
        setLeading(nil)
        textField.isEnabled = true
        textField.keyboardType = .default
        textField.autocapitalizationType = .sentences
        textField.textAlignment = .natural
    }

    /// Optional leading accessory such as an avatar.
    func setLeading(_ view: UIView?) {
        leadingView.arrangedSubviews.dropLast().forEach { $0.removeFromSuperview() }
        if let view { leadingView.insertArrangedSubview(view, at: 0) }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let onReturn { onReturn() } else { textField.resignFirstResponder() }
        return true
    }
}
