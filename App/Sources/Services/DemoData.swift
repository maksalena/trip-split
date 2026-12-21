import Foundation
import SplitCore

/// Realistic sample trip used for App Store screenshots (`-demoData` launch argument).
enum DemoData {
    static func trips(now: Date = Date()) -> [Trip] {
        let anna = Participant(name: "Anna")
        let ben = Participant(name: "Ben")
        let chloe = Participant(name: "Chloé")
        let david = Participant(name: "David")
        let everyone = [anna.id, ben.id, chloe.id, david.id]
        let calendar = Calendar.current
        func day(_ offset: Int, hour: Int = 13) -> Date {
            let base = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: 10, second: 0, of: base) ?? base
        }
        let lisbon = Trip(
            name: L10n.tr("demo.trip.lisbon"),
            emoji: "🏖️",
            baseCurrency: .euro,
            participants: [anna, ben, chloe, david],
            expenses: [
                Expense(title: L10n.tr("demo.apartment"), amount: 640, currency: .euro, payerID: anna.id,
                        split: .equal(everyone), category: .lodging, date: day(-3, hour: 10)),
                Expense(title: L10n.tr("demo.taxi"), amount: Decimal(string: "38.50")!, currency: .euro, payerID: ben.id,
                        split: .equal(everyone), category: .transport, date: day(-3, hour: 12)),
                Expense(title: L10n.tr("demo.dinner"), amount: Decimal(string: "142.80")!, currency: .euro, payerID: chloe.id,
                        split: Split(method: .shares, entries: [
                            SplitEntry(participantID: anna.id, value: 1), SplitEntry(participantID: ben.id, value: 1),
                            SplitEntry(participantID: chloe.id, value: 1), SplitEntry(participantID: david.id, value: 1)
                        ]), category: .food, date: day(-2, hour: 21)),
                Expense(title: L10n.tr("demo.nata"), amount: Decimal(string: "9.60")!, currency: .euro, payerID: david.id,
                        split: .equal(everyone), category: .food, date: day(-1, hour: 9)),
                Expense(title: L10n.tr("demo.surf"), amount: 120, currency: .usDollar, exchangeRate: Decimal(string: "0.92")!,
                        payerID: ben.id, split: .equal([ben.id, david.id]), category: .activities, date: day(-1, hour: 11)),
                Expense(title: L10n.tr("demo.groceries"), amount: Decimal(string: "54.35")!, currency: .euro, payerID: anna.id,
                        split: .equal(everyone), category: .groceries, date: day(0, hour: 18))
            ],
            settlements: [Settlement(fromID: david.id, toID: anna.id, amount: 50, date: day(0, hour: 19))],
            createdAt: day(-4),
            updatedAt: now
        )
        let alps = Trip(
            name: L10n.tr("demo.trip.ski"), emoji: "🎿", baseCurrency: Currency(code: "CHF"),
            participants: [anna, ben],
            expenses: [Expense(title: L10n.tr("demo.skipass"), amount: 158, currency: Currency(code: "CHF"), payerID: ben.id,
                               split: .equal([anna.id, ben.id]), category: .activities, date: day(-40))],
            settlements: [Settlement(fromID: anna.id, toID: ben.id, amount: 79, date: day(-39))],
            createdAt: day(-41), updatedAt: day(-39)
        )
        return [lisbon, alps]
    }
}
