import UIKit

/// Horizontal stack that becomes vertical at accessibility text sizes, so long names and
/// large amounts never truncate each other.
final class AdaptiveStackView: UIStackView {
    private let horizontalAlignment: UIStackView.Alignment

    init(arrangedSubviews: [UIView], spacing: CGFloat = 8, alignment: UIStackView.Alignment = .center) {
        horizontalAlignment = alignment
        super.init(frame: .zero)
        arrangedSubviews.forEach(addArrangedSubview)
        self.spacing = spacing
        updateAxis()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: AdaptiveStackView, _) in
            view.updateAxis()
        }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    var isStacked: Bool { traitCollection.preferredContentSizeCategory.isAccessibilityCategory }

    private func updateAxis() {
        axis = isStacked ? .vertical : .horizontal
        alignment = isStacked ? .leading : horizontalAlignment
        for case let stack as UIStackView in arrangedSubviews where stack.axis == .vertical {
            stack.alignment = isStacked ? .leading : stack.alignment
        }
    }
}
