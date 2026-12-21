import SplitCore
import UIKit

final class BalanceCell: UICollectionViewListCell {
    private let avatar = AvatarView(diameter: 36)
    private let nameLabel = UILabel()
    private let detailLabel = UILabel()
    private let netLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        nameLabel.font = Theme.Font.rounded(.body, weight: .medium)
        nameLabel.adjustsFontForContentSizeCategory = true
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = Theme.Color.secondaryText
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.numberOfLines = 0
        netLabel.font = Theme.Font.monospacedDigits(.body)
        netLabel.adjustsFontForContentSizeCategory = true
        netLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        netLabel.setContentHuggingPriority(.required, for: .horizontal)
        let text = UIStackView(arrangedSubviews: [nameLabel, detailLabel])
        text.axis = .vertical
        text.spacing = 2
        nameLabel.numberOfLines = 0
        let content = AdaptiveStackView(arrangedSubviews: [text, netLabel], spacing: Theme.Spacing.small)
        let row = UIStackView(arrangedSubviews: [avatar, content])
        row.spacing = 12
        row.alignment = .center
        contentView.addSubviews(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10)
        ])
        separatorLayoutGuide.leadingAnchor.constraint(equalTo: text.leadingAnchor).isActive = true
        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with row: BalanceRow) {
        avatar.configure(initials: row.participant.initials, colorIndex: row.colorIndex)
        nameLabel.text = row.participant.name
        detailLabel.text = row.detail
        netLabel.text = row.net
        switch row.state {
        case .owed: netLabel.textColor = Theme.Color.positive
        case .owes: netLabel.textColor = Theme.Color.negative
        case .settled: netLabel.textColor = Theme.Color.secondaryText
        }
        let meaning: String
        switch row.state {
        case .owed: meaning = L10n.tr("balances.a11y.owed")
        case .owes: meaning = L10n.tr("balances.a11y.owes")
        case .settled: meaning = ""
        }
        accessibilityLabel = [row.participant.name, row.net, meaning, row.detail].filter { !$0.isEmpty }.joined(separator: ", ")
        accessibilityIdentifier = "balance.\(row.participant.name)"
    }
}

/// "Ben → Anna  €45.00  [Mark paid]"
final class TransferCell: UICollectionViewListCell {
    let payButton = UIButton(configuration: .tinted())
    var onPay: (() -> Void)?
    private let fromAvatar = AvatarView(diameter: 30)
    private let toAvatar = AvatarView(diameter: 30)
    private let namesLabel = UILabel()
    private let amountLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        let arrow = UIImageView(image: UIImage(systemName: "arrow.right"))
        arrow.tintColor = Theme.Color.secondaryText
        arrow.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .footnote, scale: .small)
        let avatars = UIStackView(arrangedSubviews: [fromAvatar, arrow, toAvatar])
        avatars.spacing = 4
        avatars.alignment = .center
        // Keep the avatar group compact; spare width belongs to the text.
        arrow.setContentHuggingPriority(.required, for: .horizontal)
        avatars.setContentHuggingPriority(.required, for: .horizontal)
        avatars.setContentCompressionResistancePriority(.required, for: .horizontal)
        namesLabel.font = .preferredFont(forTextStyle: .subheadline)
        amountLabel.numberOfLines = 0
        namesLabel.adjustsFontForContentSizeCategory = true
        namesLabel.numberOfLines = 0
        amountLabel.font = Theme.Font.monospacedDigits(.headline)
        amountLabel.adjustsFontForContentSizeCategory = true
        let text = UIStackView(arrangedSubviews: [amountLabel, namesLabel])
        text.axis = .vertical
        text.spacing = 2
        payButton.configuration?.title = L10n.tr("balances.markPaid")
        payButton.configuration?.cornerStyle = .capsule
        payButton.configuration?.buttonSize = .small
        payButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        payButton.setContentHuggingPriority(.required, for: .horizontal)
        payButton.addAction(UIAction { [weak self] _ in self?.onPay?() }, for: .primaryActionTriggered)
        let content = AdaptiveStackView(arrangedSubviews: [text, payButton], spacing: Theme.Spacing.small)
        let row = UIStackView(arrangedSubviews: [avatars, content])
        row.spacing = 12
        row.alignment = .center
        contentView.addSubviews(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        ])
        separatorLayoutGuide.leadingAnchor.constraint(equalTo: text.leadingAnchor).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func prepareForReuse() {
        super.prepareForReuse()
        onPay = nil
    }

    func configure(with row: TransferRow) {
        fromAvatar.configure(initials: row.from.initials, colorIndex: row.fromColorIndex)
        toAvatar.configure(initials: row.to.initials, colorIndex: row.toColorIndex)
        namesLabel.text = L10n.tr("balances.transfer", row.from.name, row.to.name)
        amountLabel.text = row.amountText
        payButton.accessibilityLabel = L10n.tr("balances.markPaid.a11y", row.from.name, row.to.name, row.amountText)
        payButton.accessibilityIdentifier = "transfer.pay.\(row.from.name).\(row.to.name)"
    }
}
