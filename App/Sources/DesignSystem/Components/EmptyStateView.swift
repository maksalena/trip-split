import UIKit

final class EmptyStateView: UIView {
    let actionButton = UIButton(configuration: .filled())

    init(symbol: String, title: String, message: String, actionTitle: String?) {
        super.init(frame: .zero)
        let image = UIImageView(image: UIImage(systemName: symbol,
                                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 48, weight: .light)))
        image.tintColor = Theme.Color.accent
        image.contentMode = .scaleAspectFit

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = Theme.Font.rounded(.title2, weight: .semibold)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        let messageLabel = UILabel()
        messageLabel.text = message
        messageLabel.font = .preferredFont(forTextStyle: .subheadline)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = Theme.Color.secondaryText
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [image, titleLabel, messageLabel])
        stack.axis = .vertical
        stack.spacing = Theme.Spacing.small
        stack.setCustomSpacing(Theme.Spacing.medium, after: image)
        if let actionTitle {
            actionButton.configuration?.title = actionTitle
            actionButton.configuration?.cornerStyle = .capsule
            actionButton.configuration?.buttonSize = .large
            stack.addArrangedSubview(actionButton)
            stack.setCustomSpacing(Theme.Spacing.large, after: messageLabel)
        }
        stack.alignment = .center
        addSubviews(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -Theme.Spacing.huge),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Theme.Spacing.huge),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Theme.Spacing.huge)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
