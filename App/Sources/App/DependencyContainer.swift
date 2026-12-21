import Foundation
import SplitCore

/// Composition root: builds long-lived services once and hands them to features.
@MainActor
final class DependencyContainer {
    let store: TripStore
    let rates: ExchangeRateFetching

    init(store: TripStore, rates: ExchangeRateFetching) {
        self.store = store
        self.rates = rates
    }

    static func live() -> DependencyContainer {
        let arguments = ProcessInfo.processInfo.arguments
        // UI tests run against a clean, in-memory store for determinism.
        let repository: TripRepository
        let isTesting = arguments.contains("-demoData") || arguments.contains("-uiTesting")
        let rates = ExchangeRateService(
            provider: isTesting ? FixedRateProvider() as ExchangeRateProviding : FrankfurterClient(),
            cacheURL: isTesting ? nil : ExchangeRateService.defaultCacheURL()
        )
        if arguments.contains("-demoData") {
            repository = InMemoryTripRepository(trips: DemoData.trips())
        } else if arguments.contains("-uiTesting") {
            repository = InMemoryTripRepository()
        } else if let path = UserDefaults.standard.string(forKey: "storageDirectory") {
            // Real file storage in an isolated folder — used by the persistence UI test.
            repository = FileTripRepository(directory: URL(fileURLWithPath: path, isDirectory: true))
        } else {
            repository = FileTripRepository(directory: FileTripRepository.defaultDirectory())
        }
        return DependencyContainer(store: TripStore(repository: repository), rates: rates)
    }
}
