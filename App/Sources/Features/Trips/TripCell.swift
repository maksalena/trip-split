import UIKit

final class TripCell: UICollectionViewListCell {
    private let emojiLabel = UILabel()
    private let tile = UIView()
    private let nameLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let totalLabel = UILabel()
    private let settledBadge = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        tile.backgroundColor = Theme.Color.accent.withAlphaComponent(0.12)
        tile.layer.cornerRadius = Theme.Radius.control
        tile.layer.cornerCurve = .continuous
        emojiLabel.font = .systemFont(ofSize: 26)
        emojiLabel.textAlignment = .center
        tile.addSubviews(emojiLabel)

        nameLabel.font = Theme.Font.rounded(.headline, weight: .semibold)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.numberOfLines = 2
        subtitleLabel.font = .preferredFont(forTextStyle: .subheadline)
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = Theme.Color.secondaryText
        subtitleLabel.numberOfLines = 0
        totalLabel.font = Theme.Font.monospacedDigits(.headline)
        totalLabel.adjustsFontForContentSizeCategory = true
        totalLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        totalLabel.setContentHuggingPriority(.required, for: .horizontal)
        settledBadge.font = Theme.Font.rounded(.caption1, weight: .semibold)
        settledBadge.textColor = Theme.Color.positive
        settledBadge.text = L10n.tr("trips.settled")
        settledBadge.textAlignment = .right

        let textStack = UIStackView(arrangedSubviews: [nameLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        let trailingStack = UIStackView(arrangedSubviews: [totalLabel, settledBadge])
        trailingStack.axis = .vertical
        trailingStack.alignment = .trailing
        trailingStack.spacing = 2

        let content = AdaptiveStackView(arrangedSubviews: [textStack, trailingStack], spacing: Theme.Spacing.small)
        let row = UIStackView(arrangedSubviews: [tile, content])
        row.spacing = Theme.Spacing.medium - 4
        row.alignment = .center
        contentView.addSubviews(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
            tile.widthAnchor.constraint(equalToConstant: 48),
            tile.heightAnchor.constraint(equalToConstant: 48),
            emojiLabel.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            emojiLabel.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
        ])
        separatorLayoutGuide.leadingAnchor.constraint(equalTo: textStack.leadingAnchor).isActive = true
        accessories = [.disclosureIndicator()]
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with row: TripRow) {
        emojiLabel.text = row.emoji
        nameLabel.text = row.name
        subtitleLabel.text = row.subtitle
        totalLabel.text = row.total
        settledBadge.isHidden = !row.isSettled
        accessibilityLabel = [row.name, row.subtitle, row.total, row.isSettled ? settledBadge.text : nil]
            .compactMap { $0 }.joined(separator: ", ")
        accessibilityIdentifier = "trip.cell.\(row.name)"
    }
}
