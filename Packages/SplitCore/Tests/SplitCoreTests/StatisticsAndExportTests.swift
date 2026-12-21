import Foundation
import Testing
@testable import SplitCore

@Suite("Statistics & CSV")
struct StatisticsAndExportTests {
    let anna = Fixtures.anna, ben = Fixtures.ben
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
    let day0 = Date(timeIntervalSince1970: 1_796_947_200) // 2026-12-11 00:00 UTC

    private func trip() -> Trip {
        var food = Fixtures.equalExpense(60, paidBy: anna, among: [anna, ben])
        food.category = .food
        food.date = day0.addingTimeInterval(3600)
        var taxi = Expense(title: "Taxi, \"night\"", amount: 40, currency: .usDollar, exchangeRate: Decimal(string: "0.5")!,
                           payerID: ben.id, split: .equal([ben.id]), category: .transport,
                           date: day0.addingTimeInterval(86_400 * 2 + 60))
        taxi.note = ""
        return Fixtures.trip(participants: [anna, ben], expenses: [food, taxi],
                             settlements: [Settlement(fromID: ben.id, toID: anna.id, amount: 30, date: day0.addingTimeInterval(86_400 * 3))])
    }

    @Test func aggregates() {
        let stats = TripStatistics(trip: trip(), calendar: calendar)
        #expect(stats.total == 80)
        #expect(stats.byCategory.map(\.key) == [.food, .transport])
        #expect(stats.byCategory.map(\.fraction) == [0.75, 0.25])
        #expect(stats.byParticipant.map(\.key) == [ben.id, anna.id])
        #expect(stats.byParticipant.map(\.amount) == [50, 30])
        #expect(stats.byDay.map(\.amount) == [60, 0, 20], "gaps are filled with empty days")
        #expect(stats.dailyAverage == Decimal(string: "26.67"))
    }

    @Test func emptyTrip() {
        let stats = TripStatistics(trip: Fixtures.trip(), calendar: calendar)
        #expect(stats.total == 0)
        #expect(stats.byCategory.isEmpty)
        #expect(stats.byDay.isEmpty)
        #expect(stats.byParticipant.allSatisfy { $0.fraction == 0 })
    }

    @Test func csvHasHeaderRowsAndEscaping() {
        let csv = CSVExporter.csv(for: trip())
        let lines = csv.components(separatedBy: "\r\n").filter { !$0.isEmpty }
        #expect(lines.count == 4)
        #expect(lines[0] == "Date,Title,Category,Amount,Currency,Rate,Amount (EUR),Paid by,Share: Anna Smith,Share: Ben")
        #expect(lines[1].hasSuffix(",food,60,EUR,1,60,Anna Smith,30,30"))
        #expect(lines[2].contains("\"Taxi, \"\"night\"\"\""))
        #expect(lines[2].contains(",40,USD,0.5,20,Ben,0,20"))
        #expect(lines[3].contains("Payment: Ben → Anna Smith"))
    }

    @Test func csvNeutralizesFormulaInjection() {
        #expect(CSVExporter.escape("=HYPERLINK(\"x\")") == "\"'=HYPERLINK(\"\"x\"\")\"")
        #expect(CSVExporter.escape("-12.5") == "-12.5", "negative numbers stay numbers")
        #expect(CSVExporter.escape("plain") == "plain")
    }
}
