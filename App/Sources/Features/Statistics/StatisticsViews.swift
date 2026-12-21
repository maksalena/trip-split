import UIKit

/// One horizontal bar row: identity (icon/avatar) · name · amount, then a thin bar with the percentage.
final class StatBarRowView: UIView {
    init(bar: StatBar) {
        super.init(frame: .zero)
        let leading = Self.makeLeadingView(bar.leading)
        layout(bar: bar, leading: leading)
        isAccessibilityElement = true
        accessibilityLabel = "\(bar.title), \(bar.amount), \(bar.percent)"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private static func makeLeadingView(_ kind: StatBar.Leading) -> UIView {
        let leading: UIView
        switch kind {
        case .category(let category):
            let tile = UIView()
            tile.backgroundColor = category.color.withAlphaComponent(0.14)
            tile.layer.cornerRadius = 8
            let icon = UIImageView(image: UIImage(systemName: category.symbolName))
            icon.tintColor = category.color
            icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            tile.addSubviews(icon)
            NSLayoutConstraint.activate([
                tile.widthAnchor.constraint(equalToConstant: 28), tile.heightAnchor.constraint(equalToConstant: 28),
                icon.centerXAnchor.constraint(equalTo: tile.centerXAnchor), icon.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
            ])
            leading = tile
        case .person(let initials, let colorIndex):
            let avatar = AvatarView(diameter: 28)
            avatar.configure(initials: initials, colorIndex: colorIndex)
            leading = avatar
        }
        return leading
    }

    private func layout(bar: StatBar, leading: UIView) {

        let title = UILabel()
        title.text = bar.title
        title.font = .preferredFont(forTextStyle: .subheadline)
        title.adjustsFontForContentSizeCategory = true
        let amount = UILabel()
        amount.text = bar.amount
        amount.font = Theme.Font.monospacedDigits(.subheadline)
        amount.adjustsFontForContentSizeCategory = true
        amount.setContentCompressionResistancePriority(.required, for: .horizontal)
        amount.setContentHuggingPriority(.required, for: .horizontal)
        let top = UIStackView(arrangedSubviews: [leading, title, amount])
        top.spacing = 10
        top.alignment = .center

        let track = UIView()
        track.backgroundColor = .tertiarySystemFill
        track.layer.cornerRadius = 3
        let fill = UIView()
        fill.backgroundColor = Theme.Color.accent
        fill.layer.cornerRadius = 3
        track.addSubviews(fill)
        let percent = UILabel()
        percent.text = bar.percent
        percent.font = Theme.Font.monospacedDigits(.caption1, weight: .regular)
        percent.textColor = Theme.Color.secondaryText
        percent.textAlignment = .right
        percent.adjustsFontForContentSizeCategory = true
        percent.setContentHuggingPriority(.required, for: .horizontal)
        // Spacer matching the 28pt leading icon so the bar starts under the title.
        let indent = UIView()
        indent.widthAnchor.constraint(equalToConstant: 28).isActive = true
        let bottom = UIStackView(arrangedSubviews: [indent, track, percent])
        bottom.spacing = 10
        bottom.alignment = .center

        let column = UIStackView(arrangedSubviews: [top, bottom])
        column.axis = .vertical
        column.spacing = 6
        addSubviews(column)
        column.pinEdges(to: self)
        let proportional = fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(CGFloat(bar.relative), 0.001))
        proportional.priority = .defaultHigh // yields to the minimum nub width for tiny values
        NSLayoutConstraint.activate([
            proportional,
            track.heightAnchor.constraint(equalToConstant: 6),
            percent.widthAnchor.constraint(greaterThanOrEqualToConstant: 36),
            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            // Never fully invisible: a tiny value still shows a 6pt nub.
            fill.widthAnchor.constraint(greaterThanOrEqualToConstant: 6)
        ])
    }
}

/// Spending per day as vertical bars. Tap (or VoiceOver-focus) a bar to read its value.
final class DailyBarChartView: UIView {
    private let bars: [DayBar]
    private let caption = UILabel()
    private let barStack = UIStackView()
    private var barViews: [UIView] = []
    private var selectedIndex: Int?
    private let chartHeight: CGFloat = 120

    init(bars: [DayBar], defaultCaption: String) {
        self.bars = bars
        super.init(frame: .zero)
        caption.text = defaultCaption
        caption.font = Theme.Font.monospacedDigits(.subheadline, weight: .medium)
        caption.textColor = Theme.Color.secondaryText
        caption.adjustsFontForContentSizeCategory = true
        caption.numberOfLines = 0
        caption.accessibilityIdentifier = "stats.daily.caption"

        barStack.alignment = .bottom
        barStack.distribution = .fillEqually
        barStack.spacing = bars.count > 20 ? 2 : 4
        for (index, bar) in bars.enumerated() {
            let column = UIView()
            let fill = UIView()
            fill.backgroundColor = Theme.Color.accent
            fill.layer.cornerRadius = 4
            fill.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            column.addSubviews(fill)
            let fullWidth = fill.widthAnchor.constraint(equalTo: column.widthAnchor)
            fullWidth.priority = .defaultHigh // thin bars: capped at 28pt when there are only a few days
            NSLayoutConstraint.activate([
                column.heightAnchor.constraint(equalToConstant: chartHeight),
                fullWidth,
                fill.widthAnchor.constraint(lessThanOrEqualToConstant: 28),
                fill.centerXAnchor.constraint(equalTo: column.centerXAnchor),
                fill.bottomAnchor.constraint(equalTo: column.bottomAnchor),
                fill.heightAnchor.constraint(equalToConstant: bar.relative > 0 ? max(4, chartHeight * CGFloat(bar.relative)) : 2)
            ])
            if bar.relative == 0 { fill.backgroundColor = .tertiarySystemFill }
            column.isAccessibilityElement = true
            column.accessibilityLabel = "\(bar.label), \(bar.amount)"
            column.accessibilityTraits = .button
            column.tag = index
            column.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
            barViews.append(fill)
            barStack.addArrangedSubview(column)
        }

        let baseline = UIView()
        baseline.backgroundColor = Theme.Color.separator
        let first = UILabel(), last = UILabel()
        [first, last].forEach {
            $0.font = .preferredFont(forTextStyle: .caption2)
            $0.textColor = Theme.Color.secondaryText
            $0.adjustsFontForContentSizeCategory = true
        }
        first.text = bars.first?.label
        last.text = bars.count > 1 ? bars.last?.label : nil
        last.textAlignment = .right
        let axis = UIStackView(arrangedSubviews: [first, last])
        axis.distribution = .fillEqually

        let column = UIStackView(arrangedSubviews: [caption, barStack, baseline, axis])
        column.axis = .vertical
        column.spacing = 6
        column.setCustomSpacing(12, after: caption)
        column.setCustomSpacing(0, after: barStack)
        addSubviews(column)
        column.pinEdges(to: self)
        baseline.heightAnchor.constraint(equalToConstant: 1).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        guard let index = gesture.view?.tag, bars.indices.contains(index) else { return }
        Haptics.selection()
        selectedIndex = selectedIndex == index ? nil : index
        for (offset, fill) in barViews.enumerated() where bars[offset].relative > 0 {
            fill.alpha = selectedIndex == nil || selectedIndex == offset ? 1 : 0.35
        }
        if let selectedIndex {
            caption.text = "\(bars[selectedIndex].label) · \(bars[selectedIndex].amount)"
            caption.textColor = .label
        }
    }
}
