import Combine
import Foundation
import SplitCore

struct BalanceRow: Hashable {
    enum State: Hashable { case owed, owes, settled }
    let participant: Participant
    let colorIndex: Int
    let detail: String
    let net: String
    let state: State
}

struct TransferRow: Hashable {
    let from: Participant
    let to: Participant
    let fromColorIndex: Int
    let toColorIndex: Int
    let amount: Decimal
    let amountText: String
}

struct PaymentRow: Hashable {
    let id: UUID
    let title: String
    let subtitle: String
    let amount: String
}

@MainActor
final class BalancesViewModel {
    @Published private(set) var balances: [BalanceRow] = []
    @Published private(set) var transfers: [TransferRow] = []
    @Published private(set) var payments: [PaymentRow] = []
    @Published private(set) var trip: Trip?

    let tripID: UUID
    private let store: TripStore
    private let now: () -> Date

    init(tripID: UUID, store: TripStore, now: @escaping () -> Date = Date.init) {
        self.tripID = tripID
        self.store = store
        self.now = now
        store.publisher(for: tripID).assign(to: &$trip)
        $trip.map { $0.map(Self.makeBalances) ?? [] }.assign(to: &$balances)
        $trip.map { $0.map(Self.makeTransfers) ?? [] }.assign(to: &$transfers)
        $trip.map { $0.map(Self.makePayments) ?? [] }.assign(to: &$payments)
    }

    var currency: Currency { trip?.baseCurrency ?? .euro }

    /// Records a (possibly partial) payment. Returns false for non-positive amounts.
    @discardableResult
    func recordPayment(from: UUID, to: UUID, amount: Decimal) -> Bool {
        let rounded = amount.rounded(scale: currency.fractionDigits)
        guard rounded > 0, from != to else { return false }
        store.update(tripID) { $0.settlements.append(Settlement(fromID: from, toID: to, amount: rounded, date: now())) }
        return true
    }

    func deletePayment(_ id: UUID) {
        store.update(tripID) { $0.settlements.removeAll { $0.id == id } }
    }

    /// Plain-text summary for sharing in a group chat.
    func shareText() -> String {
        guard let trip else { return "" }
        var lines = ["\(trip.emoji) \(trip.name)",
                     L10n.tr("balances.share.total", MoneyFormatter.string(trip.totalSpent, trip.baseCurrency)), ""]
        if transfers.isEmpty {
            lines.append(L10n.tr("balances.allSettled"))
        } else {
            lines.append(L10n.tr("balances.share.header"))
            lines += transfers.map { "• \($0.from.name) → \($0.to.name): \($0.amountText)" }
        }
        lines += ["", L10n.tr("balances.share.footer")]
        return lines.joined(separator: "\n")
    }

    // MARK: - Mapping

    static func makeBalances(_ trip: Trip) -> [BalanceRow] {
        let currency = trip.baseCurrency
        return BalanceCalculator.balances(for: trip).compactMap { balance in
            guard let person = trip.participant(balance.participantID) else { return nil }
            let state: BalanceRow.State
            if balance.net.magnitude < currency.minorUnit {
                state = .settled
            } else {
                state = balance.net > 0 ? .owed : .owes
            }
            let net = state == .settled ? L10n.tr("balances.settled")
                                        : MoneyFormatter.string(balance.net, currency, showPlusSign: true)
            let detail = L10n.tr("balances.detail", MoneyFormatter.string(balance.paid, currency),
                                 MoneyFormatter.string(balance.share, currency))
            let colorIndex = trip.participants.firstIndex(of: person) ?? 0
            return BalanceRow(participant: person, colorIndex: colorIndex, detail: detail, net: net, state: state)
        }
    }

    static func makeTransfers(_ trip: Trip) -> [TransferRow] {
        BalanceCalculator.suggestedTransfers(for: trip).compactMap { transfer in
            guard let from = trip.participant(transfer.fromID), let to = trip.participant(transfer.toID) else { return nil }
            return TransferRow(from: from, to: to,
                               fromColorIndex: trip.participants.firstIndex(of: from) ?? 0,
                               toColorIndex: trip.participants.firstIndex(of: to) ?? 0,
                               amount: transfer.amount,
                               amountText: MoneyFormatter.string(transfer.amount, trip.baseCurrency))
        }
    }

    static func makePayments(_ trip: Trip) -> [PaymentRow] {
        trip.settlements.sorted { $0.date > $1.date }.compactMap { settlement in
            guard let from = trip.participant(settlement.fromID), let to = trip.participant(settlement.toID) else { return nil }
            return PaymentRow(id: settlement.id, title: "\(from.name) → \(to.name)",
                              subtitle: settlement.date.formatted(date: .abbreviated, time: .omitted),
                              amount: MoneyFormatter.string(settlement.amount, trip.baseCurrency))
        }
    }
}
