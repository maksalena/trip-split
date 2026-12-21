import Foundation

public struct ParticipantBalance: Hashable, Sendable {
    public let participantID: UUID
    /// Total this person paid for the group (base currency).
    public let paid: Decimal
    /// This person's share of all expenses (base currency).
    public let share: Decimal
    /// Net of settlements: positive = others owe them, negative = they owe others.
    public let net: Decimal
}

public struct Transfer: Hashable, Sendable {
    public let fromID: UUID
    public let toID: UUID
    public let amount: Decimal

    public init(fromID: UUID, toID: UUID, amount: Decimal) {
        self.fromID = fromID
        self.toID = toID
        self.amount = amount
    }
}

public enum BalanceCalculator {
    public static func balances(for trip: Trip) -> [ParticipantBalance] {
        let base = trip.baseCurrency
        var paid: [UUID: Decimal] = [:]
        var share: [UUID: Decimal] = [:]
        var settled: [UUID: Decimal] = [:]

        for expense in trip.expenses {
            // Invalid expenses are rejected at input time; skipping keeps balances consistent if one slips in.
            guard let shares = try? expense.baseShares(in: base) else { continue }
            paid[expense.payerID, default: 0] += expense.baseAmount(in: base)
            for (id, amount) in shares { share[id, default: 0] += amount }
        }
        for settlement in trip.settlements {
            settled[settlement.fromID, default: 0] += settlement.amount
            settled[settlement.toID, default: 0] -= settlement.amount
        }
        return trip.participants.map { participant in
            let id = participant.id
            let paidAmount = paid[id] ?? 0
            let shareAmount = share[id] ?? 0
            return ParticipantBalance(
                participantID: id,
                paid: paidAmount,
                share: shareAmount,
                net: paidAmount - shareAmount + (settled[id] ?? 0)
            )
        }
    }

    /// Suggested transfers that settle the trip with at most n-1 payments.
    public static func suggestedTransfers(for trip: Trip) -> [Transfer] {
        let nets = balances(for: trip).map { ($0.participantID, $0.net) }
        return DebtSimplifier.simplify(nets, minorUnit: trip.baseCurrency.minorUnit)
    }

    public static func isSettled(_ trip: Trip) -> Bool {
        balances(for: trip).allSatisfy { $0.net.magnitude < trip.baseCurrency.minorUnit }
    }
}

public enum DebtSimplifier {
    /// Greedy matching of the largest debtor with the largest creditor.
    /// Produces at most (n - 1) transfers and is deterministic for equal amounts (input order wins).
    private struct Party {
        let id: UUID
        var amount: Decimal
        let order: Int
    }

    public static func simplify(_ balances: [(UUID, Decimal)], minorUnit: Decimal) -> [Transfer] {
        var creditors = balances.enumerated().filter { $0.element.1 >= minorUnit }
            .map { Party(id: $0.element.0, amount: $0.element.1, order: $0.offset) }
        var debtors = balances.enumerated().filter { $0.element.1 <= -minorUnit }
            .map { Party(id: $0.element.0, amount: -$0.element.1, order: $0.offset) }
        var transfers: [Transfer] = []

        func sortDescending(_ list: inout [Party]) {
            list.sort { $0.amount == $1.amount ? $0.order < $1.order : $0.amount > $1.amount }
        }

        while !creditors.isEmpty, !debtors.isEmpty {
            sortDescending(&creditors)
            sortDescending(&debtors)
            let amount = min(creditors[0].amount, debtors[0].amount)
            transfers.append(Transfer(fromID: debtors[0].id, toID: creditors[0].id, amount: amount))
            creditors[0].amount -= amount
            debtors[0].amount -= amount
            creditors.removeAll { $0.amount < minorUnit }
            debtors.removeAll { $0.amount < minorUnit }
        }
        return transfers
    }
}
