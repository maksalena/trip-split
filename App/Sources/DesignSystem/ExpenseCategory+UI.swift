import SplitCore
import UIKit

extension ExpenseCategory {
    var title: String { L10n.tr("category.\(rawValue)") }

    var symbolName: String {
        switch self {
        case .food: "fork.knife"
        case .groceries: "cart"
        case .transport: "car"
        case .lodging: "bed.double"
        case .activities: "ticket"
        case .shopping: "bag"
        case .other: "square.grid.2x2"
        }
    }

    var color: UIColor {
        switch self {
        case .food: .systemOrange
        case .groceries: .systemGreen
        case .transport: .systemBlue
        case .lodging: .systemIndigo
        case .activities: .systemPink
        case .shopping: .systemPurple
        case .other: .systemGray
        }
    }
}
