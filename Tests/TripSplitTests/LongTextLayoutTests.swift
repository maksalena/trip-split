import SplitCore
import Testing
import UIKit
@testable import TripSplit

/// Regression: a very long amount used to take the whole row and squeeze the leading text into a
/// one-character column, stretching the cell to thousands of points.
@MainActor
@Suite("Long text layout")
struct LongTextLayoutTests {
    private static let hugeAmount = "+12 345 678 901 234 567,00 €"
    private static let longWord = String(repeating: "Александра", count: 6)

    private final class Host: NSObject, UICollectionViewDataSource {
        let make: (UICollectionView, IndexPath) -> UICollectionViewCell
        init(make: @escaping (UICollectionView, IndexPath) -> UICollectionViewCell) { self.make = make }
        func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int { 1 }
        func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
            make(cv, indexPath)
        }
    }

    /// Lays the cell out in a real list layout (self-sizing included) on an iPhone-width screen.
    private func layOut<Cell: UICollectionViewListCell>(_: Cell.Type, category: UIContentSizeCategory,
                                                        configure: @escaping (Cell) -> Void) -> Cell? {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let controller = UIViewController()
        controller.traitOverrides.preferredContentSizeCategory = category
        window.rootViewController = controller
        let list = UICollectionView(frame: window.bounds, collectionViewLayout:
            UICollectionViewCompositionalLayout.list(using: .init(appearance: .insetGrouped)))
        list.register(Cell.self, forCellWithReuseIdentifier: "cell")
        let host = Host { list, indexPath in
            let cell = list.dequeueReusableCell(withReuseIdentifier: "cell", for: indexPath) as! Cell
            configure(cell)
            return cell
        }
        list.dataSource = host
        controller.view.addSubview(list)
        window.isHidden = false
        list.layoutIfNeeded()
        return withExtendedLifetime(host) { list.visibleCells.first as? Cell }
    }

    private func label(_ text: String, in view: UIView) -> UILabel? {
        for sub in view.subviews {
            if let label = sub as? UILabel, label.text == text { return label }
            if let found = label(text, in: sub) { return found }
        }
        return nil
    }

    private func expectReadable(_ cell: UICollectionViewCell?, text: String, amount: String) {
        guard let cell, let textLabel = label(text, in: cell.contentView),
              let amountLabel = label(amount, in: cell.contentView) else {
            Issue.record("cell or labels not found")
            return
        }
        #expect(textLabel.bounds.width > cell.bounds.width * 0.3, "text keeps a real column next to a huge amount")
        #expect(cell.bounds.height < 250, "cell doesn't stretch to the height of a squeezed text column")
        #expect(amountLabel.bounds.width > 0)
    }

    @Test(arguments: [UIContentSizeCategory.large, .accessibilityLarge])
    func expenseCell(category: UIContentSizeCategory) {
        let cell = layOut(ExpenseCell.self, category: category) {
            $0.configure(with: ExpenseRow(id: UUID(), title: Self.longWord, subtitle: "Anna · Everyone",
                                          amount: Self.hugeAmount, originalAmount: "999 999 999 999,00 $",
                                          category: .food))
        }
        expectReadable(cell, text: Self.longWord, amount: Self.hugeAmount)
    }

    @Test(arguments: [UIContentSizeCategory.large, .accessibilityLarge])
    func balanceCell(category: UIContentSizeCategory) {
        let cell = layOut(BalanceCell.self, category: category) {
            $0.configure(with: BalanceRow(participant: Participant(name: Self.longWord), colorIndex: 0,
                                          detail: "Paid €100 · share €50", net: Self.hugeAmount, state: .owed))
        }
        expectReadable(cell, text: Self.longWord, amount: Self.hugeAmount)
    }

    @Test(arguments: [UIContentSizeCategory.large, .accessibilityLarge])
    func tripCell(category: UIContentSizeCategory) {
        let cell = layOut(TripCell.self, category: category) {
            $0.configure(with: TripRow(id: UUID(), emoji: "🏔️", name: Self.longWord, subtitle: "3 people",
                                       total: Self.hugeAmount, isSettled: true))
        }
        expectReadable(cell, text: Self.longWord, amount: Self.hugeAmount)
    }

    /// Regression: a short amount must hug its text, leaving the rest of the row to the title/subtitle.
    @Test func shortAmountLeavesRoomForText() {
        let subtitle = "Anna paid · split by everyone"
        let cell = layOut(ExpenseCell.self, category: .large) {
            $0.configure(with: ExpenseRow(id: UUID(), title: "Groceries", subtitle: subtitle,
                                          amount: "€54.35", originalAmount: nil, category: .groceries))
        }
        guard let cell, let subtitleLabel = label(subtitle, in: cell.contentView),
              let amountLabel = label("€54.35", in: cell.contentView) else {
            Issue.record("cell or labels not found")
            return
        }
        #expect(subtitleLabel.bounds.height < subtitleLabel.font.lineHeight * 1.5,
                "a short subtitle stays on one line next to a short amount")
        #expect(amountLabel.bounds.width >= amountLabel.intrinsicContentSize.width - 0.5, "amount isn't shrunk")
    }
}
