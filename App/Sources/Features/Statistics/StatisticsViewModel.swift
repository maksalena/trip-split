import Foundation
import SplitCore
import UIKit

struct StatBar: Hashable {
    enum Leading: Hashable {
        case category(ExpenseCategory)
        case person(initials: String, colorIndex: Int)
    }
    let leading: Leading
    let title: String
    let amount: String
    let percent: String
    let fraction: Double
    /// Bar length relative to the largest row, so the top row fills the track.
    let relative: Double
}

struct DayBar: Hashable {
    let date: Date
    let label: String
    let amount: String
    let relative: Double
}

@MainActor
struct StatisticsViewModel {
    let total: String
    let dailyAverage: String
    let dayCount: Int
    let categories: [StatBar]
    let people: [StatBar]
    let days: [DayBar]
    let isEmpty: Bool

    init(trip: Trip, calendar: Calendar = .current) {
        let stats = TripStatistics(trip: trip, calendar: calendar)
        let currency = trip.baseCurrency
        let percentStyle = FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0))
        total = MoneyFormatter.string(stats.total, currency)
        dailyAverage = MoneyFormatter.string(stats.dailyAverage, currency)
        dayCount = stats.byDay.count
        isEmpty = trip.expenses.isEmpty

        let maxCategory = stats.byCategory.first?.amount ?? 0
        categories = stats.byCategory.map {
            StatBar(leading: .category($0.key), title: $0.key.title, amount: MoneyFormatter.string($0.amount, currency),
                    percent: $0.fraction.formatted(percentStyle), fraction: $0.fraction,
                    relative: maxCategory > 0 ? ($0.amount / maxCategory).doubleValue : 0)
        }
        let maxPerson = stats.byParticipant.first?.amount ?? 0
        people = stats.byParticipant.compactMap { slice in
            guard let index = trip.participants.firstIndex(where: { $0.id == slice.key }) else { return nil }
            let person = trip.participants[index]
            return StatBar(leading: .person(initials: person.initials, colorIndex: index), title: person.name,
                           amount: MoneyFormatter.string(slice.amount, currency),
                           percent: slice.fraction.formatted(percentStyle), fraction: slice.fraction,
                           relative: maxPerson > 0 ? (slice.amount / maxPerson).doubleValue : 0)
        }
        let maxDay = stats.byDay.map(\.amount).max() ?? 0
        days = stats.byDay.map {
            DayBar(date: $0.key, label: $0.key.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                   amount: MoneyFormatter.string($0.amount, currency),
                   relative: maxDay > 0 ? ($0.amount / maxDay).doubleValue : 0)
        }
    }
}
