import UIKit

/// Circle with initials; color is derived from the name so it's stable across launches.
final class AvatarView: UIView {
    private let label = UILabel()
    private let diameter: CGFloat

    /// Red and green are reserved for "owes" / "is owed", so they're not used for people.
    static let palette: [UIColor] = [.systemOrange, .systemIndigo, .systemTeal, .systemPink, .systemBlue,
                                     .systemPurple, .systemBrown, .systemCyan, .systemMint, .systemYellow]

    init(diameter: CGFloat = 36) {
        self.diameter = diameter
        super.init(frame: .zero)
        layer.cornerRadius = diameter / 2
        label.font = .systemFont(ofSize: diameter * 0.38, weight: .semibold)
        label.textColor = .white
        label.textAlignment = .center
        addSubviews(label)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: diameter),
            heightAnchor.constraint(equalToConstant: diameter),
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        isAccessibilityElement = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// `colorIndex` is the person's position in the trip, so everyone in a trip gets a distinct color.
    func configure(initials: String, colorIndex: Int) {
        label.text = initials
        backgroundColor = Self.color(at: colorIndex)
    }

    static func color(at index: Int) -> UIColor {
        palette[((index % palette.count) + palette.count) % palette.count]
    }
}
