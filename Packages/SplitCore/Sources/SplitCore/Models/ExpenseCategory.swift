import Foundation

public enum ExpenseCategory: String, CaseIterable, Codable, Sendable {
    case food
    case groceries
    case transport
    case lodging
    case activities
    case shopping
    case other
}
