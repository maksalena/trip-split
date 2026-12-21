import UIKit

/// Card at the top of a trip: total spent, per-person average and settle status.
final class TripSummaryCell: UICollectionViewListCell {
    private let totalCaption = UILabel()
    private let totalLabel = UILabel()
    private let perPersonStat = StatView()
    private let countStat = StatView()
    private let statusIcon = UIImageView()
    private let statusLabel = UILabel()
    let balancesButton = UIButton(configuration: .tinted())

    override init(frame: CGRect) {
        super.init(frame: frame)
        totalCaption.text = L10n.tr("detail.total")
        totalCaption.font = .preferredFont(forTextStyle: .subheadline)
        totalCaption.textColor = Theme.Color.secondaryText
        totalCaption.adjustsFontForContentSizeCategory = true
        totalLabel.font = Theme.Font.monospacedDigits(.largeTitle, weight: .bold)
        totalLabel.adjustsFontForContentSizeCategory = true
        totalLabel.adjustsFontSizeToFitWidth = true
        totalLabel.minimumScaleFactor = 0.6
        totalLabel.accessibilityIdentifier = "detail.total"
        perPersonStat.caption = L10n.tr("detail.perPerson")
        countStat.caption = L10n.tr("detail.expenses")

        let stats = AdaptiveStackView(arrangedSubviews: [perPersonStat, countStat], spacing: Theme.Spacing.medium,
                                      alignment: .fill)
        stats.distribution = .fillEqually
        stats.spacing = Theme.Spacing.medium

        statusLabel.font = Theme.Font.rounded(.subheadline, weight: .medium)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.numberOfLines = 0
        statusIcon.setContentHuggingPriority(.required, for: .horizontal)
        statusIcon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .subheadline)
        balancesButton.configuration?.title = L10n.tr("detail.balances")
        balancesButton.configuration?.image = UIImage(systemName: "arrow.left.arrow.right")
        balancesButton.configuration?.imagePadding = Theme.Spacing.small
        balancesButton.configuration?.cornerStyle = .capsule
        balancesButton.accessibilityIdentifier = "detail.balances"
        let statusRow = AdaptiveStackView(arrangedSubviews: [statusIcon, statusLabel], spacing: Theme.Spacing.small)

        let stack = UIStackView(arrangedSubviews: [totalCaption, totalLabel, stats, statusRow, balancesButton])
        stack.axis = .vertical
        stack.spacing = Theme.Spacing.tiny
        stack.setCustomSpacing(Theme.Spacing.medium, after: totalLabel)
        stack.setCustomSpacing(Theme.Spacing.medium, after: stats)
        stack.setCustomSpacing(Theme.Spacing.medium, after: statusRow)
        contentView.addSubviews(stack)
        stack.pinEdges(to: contentView, insets: UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with summary: TripSummary, hasExpenses: Bool) {
        totalLabel.text = summary.total
        perPersonStat.value = summary.perPerson
        countStat.value = summary.expenseCount
        statusLabel.text = summary.status
        statusIcon.image = UIImage(systemName: summary.isSettled ? "checkmark.circle.fill" : "circle.dashed")
        let color = summary.isSettled ? Theme.Color.positive : Theme.Color.secondaryText
        statusIcon.tintColor = color
        statusLabel.textColor = color
        balancesButton.isHidden = !hasExpenses
    }
}

private final class StatView: UIView {
    private let captionLabel = UILabel()
    private let valueLabel = UILabel()

    var caption: String? {
        get { captionLabel.text }
        set { captionLabel.text = newValue }
    }

    var value: String? {
        get { valueLabel.text }
        set { valueLabel.text = newValue }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        captionLabel.font = .preferredFont(forTextStyle: .caption1)
        captionLabel.textColor = Theme.Color.secondaryText
        captionLabel.adjustsFontForContentSizeCategory = true
        valueLabel.font = Theme.Font.monospacedDigits(.title3)
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.adjustsFontSizeToFitWidth = true
        let stack = UIStackView(arrangedSubviews: [captionLabel, valueLabel])
        stack.axis = .vertical
        stack.spacing = 2
        addSubviews(stack)
        stack.pinEdges(to: self)
        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var accessibilityLabel: String? {
        get { [caption, value].compactMap { $0 }.joined(separator: ": ") }
        set { _ = newValue }
    }
}
