import SplitCore
import UIKit

final class StatisticsViewController: UIViewController {
    private let viewModel: StatisticsViewModel

    init(viewModel: StatisticsViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.tr("stats.title")
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Theme.Color.background

        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = true
        scroll.accessibilityIdentifier = "stats.scroll"
        view.addSubview(scroll)
        scroll.pinEdges(to: view)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = Theme.Spacing.medium
        scroll.addSubviews(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: Theme.Spacing.medium),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -Theme.Spacing.large),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: Theme.Spacing.medium + 4),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -Theme.Spacing.medium - 4)
        ])

        guard !viewModel.isEmpty else {
            let empty = EmptyStateView(symbol: "chart.bar", title: L10n.tr("stats.empty.title"),
                                       message: L10n.tr("stats.empty.message"), actionTitle: nil)
            view.addSubview(empty)
            empty.pinEdges(to: view)
            return
        }
        stack.addArrangedSubview(makeHeroCard())
        let categories = CardView(title: L10n.tr("stats.byCategory"))
        viewModel.categories.forEach { categories.contentStack.addArrangedSubview(StatBarRowView(bar: $0)) }
        stack.addArrangedSubview(categories)
        if viewModel.days.count > 1 {
            let daily = CardView(title: L10n.tr("stats.byDay"))
            daily.contentStack.addArrangedSubview(DailyBarChartView(bars: viewModel.days,
                                                                    defaultCaption: L10n.tr("stats.byDay.hint")))
            stack.addArrangedSubview(daily)
        }
        let people = CardView(title: L10n.tr("stats.byPerson"))
        let note = UILabel()
        note.text = L10n.tr("stats.byPerson.note")
        note.font = .preferredFont(forTextStyle: .footnote)
        note.textColor = Theme.Color.secondaryText
        note.numberOfLines = 0
        note.adjustsFontForContentSizeCategory = true
        people.contentStack.addArrangedSubview(note)
        viewModel.people.forEach { people.contentStack.addArrangedSubview(StatBarRowView(bar: $0)) }
        stack.addArrangedSubview(people)
    }

    private func makeHeroCard() -> UIView {
        let card = CardView(title: nil)
        func stat(_ caption: String, _ value: String, style: UIFont.TextStyle, id: String) -> UIView {
            let captionLabel = UILabel()
            captionLabel.text = caption
            captionLabel.font = .preferredFont(forTextStyle: .caption1)
            captionLabel.textColor = Theme.Color.secondaryText
            captionLabel.adjustsFontForContentSizeCategory = true
            let valueLabel = UILabel()
            valueLabel.text = value
            valueLabel.font = Theme.Font.monospacedDigits(style, weight: .bold)
            valueLabel.adjustsFontForContentSizeCategory = true
            valueLabel.adjustsFontSizeToFitWidth = true
            valueLabel.accessibilityIdentifier = id
            let stack = UIStackView(arrangedSubviews: [captionLabel, valueLabel])
            stack.axis = .vertical
            stack.spacing = 2
            return stack
        }
        let row = UIStackView(arrangedSubviews: [
            stat(L10n.tr("stats.perDay"), viewModel.dailyAverage, style: .title3, id: "stats.perDay"),
            stat(L10n.tr("stats.days"), "\(viewModel.dayCount)", style: .title3, id: "stats.days")
        ])
        row.distribution = .fillEqually
        card.contentStack.addArrangedSubview(stat(L10n.tr("detail.total"), viewModel.total, style: .largeTitle, id: "stats.total"))
        card.contentStack.addArrangedSubview(row)
        return card
    }
}
