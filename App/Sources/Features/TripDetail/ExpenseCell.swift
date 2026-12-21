import UIKit

final class ExpenseCell: UICollectionViewListCell {
    private let iconTile = UIView()
    private let icon = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let amountLabel = UILabel()
    private let originalLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        iconTile.layer.cornerRadius = 10
        iconTile.layer.cornerCurve = .continuous
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        iconTile.addSubviews(icon)

        titleLabel.font = Theme.Font.rounded(.body, weight: .medium)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 2
        subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        subtitleLabel.textColor = Theme.Color.secondaryText
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.numberOfLines = 0
        amountLabel.font = Theme.Font.monospacedDigits(.body)
        amountLabel.adjustsFontForContentSizeCategory = true
        originalLabel.font = .preferredFont(forTextStyle: .caption1)
        originalLabel.textColor = Theme.Color.secondaryText
        originalLabel.adjustsFontForContentSizeCategory = true
        [amountLabel, originalLabel].forEach {
            $0.setContentCompressionResistancePriority(.required, for: .horizontal)
            $0.setContentHuggingPriority(.required, for: .horizontal)
        }

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        let amountStack = UIStackView(arrangedSubviews: [amountLabel, originalLabel])
        amountStack.axis = .vertical
        amountStack.alignment = .trailing
        amountStack.spacing = 2

        let content = AdaptiveStackView(arrangedSubviews: [textStack, amountStack], spacing: Theme.Spacing.small)
        let row = UIStackView(arrangedSubviews: [iconTile, content])
        row.spacing = 12
        row.alignment = .center
        contentView.addSubviews(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            iconTile.widthAnchor.constraint(equalToConstant: 36),
            iconTile.heightAnchor.constraint(equalToConstant: 36),
            icon.centerXAnchor.constraint(equalTo: iconTile.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconTile.centerYAnchor)
        ])
        separatorLayoutGuide.leadingAnchor.constraint(equalTo: textStack.leadingAnchor).isActive = true
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with row: ExpenseRow) {
        icon.image = UIImage(systemName: row.category.symbolName)
        icon.tintColor = row.category.color
        iconTile.backgroundColor = row.category.color.withAlphaComponent(0.14)
        titleLabel.text = row.title
        subtitleLabel.text = row.subtitle
        amountLabel.text = row.amount
        originalLabel.text = row.originalAmount
        originalLabel.isHidden = row.originalAmount == nil
        accessibilityLabel = [row.title, row.amount, row.originalAmount, row.subtitle, row.category.title]
            .compactMap { $0 }.joined(separator: ", ")
        accessibilityIdentifier = "expense.cell.\(row.title)"
    }
}
