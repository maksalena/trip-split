import UIKit

/// Rounded surface with a title, used to group content on scrolling screens.
final class CardView: UIView {
    let contentStack = UIStackView()

    init(title: String?) {
        super.init(frame: .zero)
        backgroundColor = Theme.Color.card
        layer.cornerRadius = Theme.Radius.card + 6
        layer.cornerCurve = .continuous
        contentStack.axis = .vertical
        contentStack.spacing = 14
        if let title {
            let label = UILabel()
            label.text = title
            label.font = Theme.Font.rounded(.headline, weight: .semibold)
            label.adjustsFontForContentSizeCategory = true
            label.accessibilityTraits = .header
            contentStack.addArrangedSubview(label)
        }
        addSubviews(contentStack)
        contentStack.pinEdges(to: self, insets: UIEdgeInsets(top: 18, left: 18, bottom: 18, right: 18))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
