import UIKit

/// Horizontal stack that becomes vertical at accessibility text sizes, so long names and
/// large amounts never truncate each other.
final class AdaptiveStackView: UIStackView {
    private let horizontalAlignment: UIStackView.Alignment
    /// Alignments of nested vertical stacks in horizontal mode, restored when leaving stacked mode.
    private var nestedAlignments: [ObjectIdentifier: UIStackView.Alignment] = [:]
    private var trailingWidthCap: NSLayoutConstraint?

    /// - Parameter trailingMaxWidthFraction: In horizontal mode the last arranged subview (an amount,
    ///   a badge) may take at most this share of the row. Without a cap a very long value wins the
    ///   width and squeezes the leading text into a one-character column that stretches the cell.
    init(arrangedSubviews: [UIView], spacing: CGFloat = 8, alignment: UIStackView.Alignment = .center,
         trailingMaxWidthFraction: CGFloat? = nil) {
        horizontalAlignment = alignment
        super.init(frame: .zero)
        arrangedSubviews.forEach(addArrangedSubview)
        self.spacing = spacing
        for case let stack as UIStackView in arrangedSubviews where stack.axis == .vertical {
            nestedAlignments[ObjectIdentifier(stack)] = stack.alignment
        }
        if let fraction = trailingMaxWidthFraction, let trailing = arrangedSubviews.last {
            trailingWidthCap = trailing.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: fraction)
        }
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
            stack.alignment = isStacked ? .leading : nestedAlignments[ObjectIdentifier(stack)] ?? stack.alignment
        }
        trailingWidthCap?.isActive = !isStacked
    }
}

extension UILabel {
    /// Setup for a money value next to text: hugs its width when it fits; when a huge value would
    /// exceed the row's width cap, the font shrinks instead. Single-line on purpose — a multi-line
    /// label has no definite intrinsic width, so its column would grow to the cap and push the text.
    func configureAsTrailingAmount() {
        numberOfLines = 1
        adjustsFontSizeToFitWidth = true
        minimumScaleFactor = 0.5
        textAlignment = effectiveUserInterfaceLayoutDirection == .rightToLeft ? .left : .right
        // Just below required, so the row's width cap wins for huge values instead of conflicting.
        setContentCompressionResistancePriority(.required - 1, for: .horizontal)
        setContentHuggingPriority(.required, for: .horizontal)
    }
}
