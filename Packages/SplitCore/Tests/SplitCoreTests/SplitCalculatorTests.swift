import Foundation
import Testing
@testable import SplitCore

@Suite("Split calculator")
struct SplitCalculatorTests {
    let ids = [Fixtures.anna.id, Fixtures.ben.id, Fixtures.chris.id]

    @Test func equalSplitDistributesLeftoverCents() throws {
        let shares = try SplitCalculator.shares(of: 100, split: .equal(ids), currency: .euro)
        #expect(shares[ids[0]] == Decimal(string: "33.34"))
        #expect(shares[ids[1]] == Decimal(string: "33.33"))
        #expect(shares[ids[2]] == Decimal(string: "33.33"))
    }

    @Test func zeroDecimalCurrency() throws {
        let shares = try SplitCalculator.shares(of: 1000, split: .equal(ids), currency: Currency(code: "JPY"))
        #expect(shares.values.sorted() == [333, 333, 334])
    }

    @Test func sharesSplitIsWeighted() throws {
        let split = Split(method: .shares, entries: [
            SplitEntry(participantID: ids[0], value: 2),
            SplitEntry(participantID: ids[1], value: 1),
            SplitEntry(participantID: ids[2], value: 0)
        ])
        let shares = try SplitCalculator.shares(of: 90, split: split, currency: .euro)
        #expect(shares == [ids[0]: 60, ids[1]: 30])
    }

    @Test func percentageSplit() throws {
        let split = Split(method: .percentage, entries: [
            SplitEntry(participantID: ids[0], value: 50),
            SplitEntry(participantID: ids[1], value: Decimal(string: "33.33")!),
            SplitEntry(participantID: ids[2], value: Decimal(string: "16.67")!)
        ])
        let shares = try SplitCalculator.shares(of: Decimal(string: "10.01")!, split: split, currency: .euro)
        #expect(shares.values.reduce(0, +) == Decimal(string: "10.01"))
        // Largest remainders: Chris .0087, Ben .0063, Anna .005 -> leftover 2 cents go to Chris and Ben.
        #expect(shares == [ids[0]: 5, ids[1]: Decimal(string: "3.34")!, ids[2]: Decimal(string: "1.67")!])
    }

    @Test func percentageMustSumTo100() {
        let split = Split(method: .percentage, entries: [SplitEntry(participantID: ids[0], value: 60),
                                                         SplitEntry(participantID: ids[1], value: 30)])
        #expect(SplitCalculator.validate(total: 10, split: split, currency: .euro) == .percentageSumMismatch(actual: 90))
    }

    @Test func exactSplitMustMatchTotal() throws {
        let good = Split(method: .exact, entries: [SplitEntry(participantID: ids[0], value: Decimal(string: "7.5")!),
                                                   SplitEntry(participantID: ids[1], value: Decimal(string: "2.5")!)])
        #expect(try SplitCalculator.shares(of: 10, split: good, currency: .euro) == [ids[0]: 7.5, ids[1]: 2.5])
        let bad = Split(method: .exact, entries: [SplitEntry(participantID: ids[0], value: 7)])
        #expect(SplitCalculator.validate(total: 10, split: bad, currency: .euro) == .exactSumMismatch(expected: 10, actual: 7))
    }

    @Test func rejectsInvalidInput() {
        #expect(SplitCalculator.validate(total: 0, split: .equal(ids), currency: .euro) == .nonPositiveAmount)
        #expect(SplitCalculator.validate(total: 10, split: .equal([]), currency: .euro) == .noParticipants)
        let negative = Split(method: .shares, entries: [SplitEntry(participantID: ids[0], value: -1)])
        #expect(SplitCalculator.validate(total: 10, split: negative, currency: .euro) == .negativeValue)
        let zeroShares = Split(method: .shares, entries: [SplitEntry(participantID: ids[0], value: 0)])
        #expect(SplitCalculator.validate(total: 10, split: zeroShares, currency: .euro) == .noParticipants)
    }

    @Test func foreignCurrencySharesSumToBaseAmount() throws {
        let expense = Fixtures.equalExpense(100, paidBy: Fixtures.anna, among: [Fixtures.anna, Fixtures.ben, Fixtures.chris],
                                            currency: .usDollar, rate: Decimal(string: "0.9137")!)
        let shares = try expense.baseShares(in: .euro)
        #expect(expense.baseAmount(in: .euro) == Decimal(string: "91.37"))
        #expect(shares.values.reduce(0, +) == Decimal(string: "91.37"))
    }

    /// Property: for random totals, weights and currencies, shares always sum to the total exactly.
    @Test func sharesAlwaysSumToTotal() throws {
        var rng = SeededGenerator(seed: 42)
        let currencies = [Currency.euro, Currency(code: "JPY"), Currency.usDollar]
        for _ in 0..<500 {
            let people = (0..<Int.random(in: 1...9, using: &rng)).map { _ in UUID() }
            let currency = currencies.randomElement(using: &rng)!
            let cents = Decimal(Int.random(in: 1...1_000_000, using: &rng))
            let total = (cents * currency.minorUnit).rounded(scale: currency.fractionDigits)
            guard total > 0 else { continue }
            let split = Split(method: .shares, entries: people.map {
                SplitEntry(participantID: $0, value: Decimal(Int.random(in: 1...5, using: &rng)))
            })
            let shares = try SplitCalculator.shares(of: total, split: split, currency: currency)
            #expect(shares.values.reduce(0, +) == total)
            #expect(shares.values.allSatisfy { $0 >= 0 })
        }
    }
}

/// Deterministic RNG (SplitMix64) so property tests are reproducible.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
