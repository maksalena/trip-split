import UIKit

/// Central place for colors, typography and spacing — keeps the minimal look consistent.
enum Theme {
    enum Color {
        static let accent = UIColor(named: "AccentColor") ?? .systemTeal
        static let positive = UIColor(named: "Positive") ?? .systemGreen
        static let negative = UIColor(named: "Negative") ?? .systemRed
        static let background = UIColor.systemGroupedBackground
        static let card = UIColor.secondarySystemGroupedBackground
        static let primaryText = UIColor.label
        static let secondaryText = UIColor.secondaryLabel
        static let separator = UIColor.separator
    }

    enum Spacing {
        static let tiny: CGFloat = 4
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let huge: CGFloat = 32
    }

    enum Radius {
        static let card: CGFloat = 16
        static let control: CGFloat = 12
    }

    enum Font {
        static func rounded(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular) -> UIFont {
            // Use the size at the default category and let UIFontMetrics scale it exactly once.
            // (Starting from `preferredFont` at the current category would scale twice.)
            let defaultTraits = UITraitCollection(preferredContentSizeCategory: .large)
            let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: defaultTraits)
            let weighted = UIFont.systemFont(ofSize: base.pointSize, weight: weight)
            let descriptor = weighted.fontDescriptor.withDesign(.rounded) ?? weighted.fontDescriptor
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: base.pointSize))
        }

        static func monospacedDigits(_ style: UIFont.TextStyle, weight: UIFont.Weight = .semibold) -> UIFont {
            let font = rounded(style, weight: weight)
            let descriptor = font.fontDescriptor.addingAttributes([
                .featureSettings: [[
                    UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
                    UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector
                ]]
            ])
            return UIFont(descriptor: descriptor, size: 0)
        }
    }

    @MainActor
    static func applyGlobalAppearance() {
        let largeTitle = Font.rounded(.largeTitle, weight: .bold)
        let title = Font.rounded(.headline, weight: .semibold)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.largeTitleTextAttributes = [.font: largeTitle]
        appearance.titleTextAttributes = [.font: title]
        UINavigationBar.appearance().standardAppearance = appearance
        let scrollEdge = UINavigationBarAppearance()
        scrollEdge.configureWithTransparentBackground()
        scrollEdge.largeTitleTextAttributes = [.font: largeTitle]
        scrollEdge.titleTextAttributes = [.font: title]
        UINavigationBar.appearance().scrollEdgeAppearance = scrollEdge
    }
}
