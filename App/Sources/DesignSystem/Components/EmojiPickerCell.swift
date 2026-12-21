import UIKit

/// Horizontal row of selectable emojis.
final class EmojiPickerCell: UITableViewCell {
    static let reuseID = "EmojiPickerCell"
    static let options = ["✈️", "🏖️", "🏔️", "🏕️", "🚗", "🚆", "🏙️", "🎿", "🛳️", "🎉", "🍷", "🌴", "🗺️", "⛺️", "🏝️", "🎒"]
    var onSelect: ((String) -> Void)?
    private var buttons: [UIButton] = []
    private(set) var selectedEmoji: String?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        let stack = UIStackView()
        stack.spacing = Theme.Spacing.small
        for emoji in Self.options {
            var config = UIButton.Configuration.plain()
            config.title = emoji
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
                var attributes = $0
                attributes.font = .systemFont(ofSize: 26)
                return attributes
            }
            config.background.cornerRadius = Theme.Radius.control
            let button = UIButton(configuration: config)
            button.accessibilityLabel = emoji
            button.addAction(UIAction { [weak self] _ in
                self?.select(emoji)
                self?.onSelect?(emoji)
                Haptics.selection()
            }, for: .primaryActionTriggered)
            button.widthAnchor.constraint(equalToConstant: 48).isActive = true
            button.heightAnchor.constraint(equalToConstant: 48).isActive = true
            buttons.append(button)
            stack.addArrangedSubview(button)
        }
        contentView.addSubviews(scroll)
        scroll.addSubviews(stack)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: contentView.topAnchor, constant: Theme.Spacing.small),
            scroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -Theme.Spacing.small),
            scroll.heightAnchor.constraint(equalToConstant: 48),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: Theme.Spacing.small + 4),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -Theme.Spacing.small - 4),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func select(_ emoji: String) {
        selectedEmoji = emoji
        for button in buttons {
            let isSelected = button.configuration?.title == emoji
            button.configuration?.background.backgroundColor = isSelected ? Theme.Color.accent.withAlphaComponent(0.18) : .clear
            button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }
}
