import Foundation

/// RFC 4180 CSV of a trip's expenses — opens in Numbers, Excel and Google Sheets.
public enum CSVExporter {
    public static func csv(for trip: Trip, headers: Headers = .english) -> String {
        let base = trip.baseCurrency
        let people = trip.participants
        var rows: [[String]] = [[headers.date, headers.title, headers.category, headers.amount, headers.currency,
                                 headers.rate, "\(headers.amount) (\(base.code))", headers.paidBy]
                                + people.map { "\(headers.shareOf) \($0.name)" }]
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withFullDate]
        dateFormatter.timeZone = .current
        for expense in trip.expenses.sorted(by: { $0.date < $1.date }) {
            let shares = (try? expense.baseShares(in: base)) ?? [:]
            rows.append([
                dateFormatter.string(from: expense.date),
                expense.title,
                expense.category.rawValue,
                plain(expense.amount),
                expense.currency.code,
                plain(expense.exchangeRate),
                plain(expense.baseAmount(in: base)),
                trip.participant(expense.payerID)?.name ?? ""
            ] + people.map { plain(shares[$0.id] ?? 0) })
        }
        for settlement in trip.settlements.sorted(by: { $0.date < $1.date }) {
            let from = trip.participant(settlement.fromID)?.name ?? ""
            let to = trip.participant(settlement.toID)?.name ?? ""
            rows.append([dateFormatter.string(from: settlement.date), "\(headers.payment): \(from) → \(to)", "payment",
                         plain(settlement.amount), base.code, "1", plain(settlement.amount), from]
                        + people.map { _ in "" })
        }
        return rows.map { $0.map(escape).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    public struct Headers: Sendable {
        public var date, title, category, amount, currency, rate, paidBy, shareOf, payment: String

        public init(date: String, title: String, category: String, amount: String, currency: String,
                    rate: String, paidBy: String, shareOf: String, payment: String) {
            self.date = date
            self.title = title
            self.category = category
            self.amount = amount
            self.currency = currency
            self.rate = rate
            self.paidBy = paidBy
            self.shareOf = shareOf
            self.payment = payment
        }

        public static let english = Headers(date: "Date", title: "Title", category: "Category", amount: "Amount",
                                            currency: "Currency", rate: "Rate", paidBy: "Paid by", shareOf: "Share:",
                                            payment: "Payment")
    }

    /// Locale-independent number ("1234.5"), so spreadsheets parse it regardless of region.
    static func plain(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }

    static func escape(_ field: String) -> String {
        // Prevent CSV/formula injection when opened in spreadsheet apps.
        var field = field
        if let first = field.first, "=+-@".contains(first), Decimal(string: field) == nil {
            field = "'" + field
        }
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
