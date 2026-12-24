# TripSplit

An iPhone app for splitting expenses on a trip with friends. You log who paid for what, in whatever
currency, and at the end it tells everyone who to pay and how much, using as few transfers as possible.

It works offline, has no accounts, and keeps everything on the phone.

<p align="center">
  <img src="docs/screenshots/01-list.png" width="18%" />
  <img src="docs/screenshots/02-detail.png" width="18%" />
  <img src="docs/screenshots/03-balances.png" width="18%" />
  <img src="docs/screenshots/04-editExpense.png" width="18%" />
  <img src="docs/screenshots/05-stats.png" width="18%" />
</p>

## What it does

- Trips with an emoji, a base currency and a list of people. You can't delete someone who's already part of an expense.
- Four ways to split an expense: equally, by exact amounts, by percent or by shares. The form shows each person's part as you type and won't save if the numbers don't add up.
- Expenses in any currency. Rates come from the free [Frankfurter](https://frankfurter.dev) API (ECB data) and are cached, so it still works offline with the last known rate. You can also type the rate yourself.
- Balances for each person and a short list of transfers that settles the group. You can record full or partial payments, swipe to undo one, and share a text summary to a group chat.
- Simple stats: spending by category, by day and by person.
- Send a whole trip to a friend as a `.tripsplit` file (AirDrop, Messages, Files). It opens straight in the app, and if they already have that trip, they can replace it or keep both. There's also CSV export for Numbers or Excel.
- English and Russian, dark mode, VoiceOver, and Dynamic Type all the way to the largest accessibility sizes.

## How it's built

Swift 6 and UIKit, with all UI in code. The app uses MVVM with a coordinator for navigation.

All the logic that doesn't need UIKit (models, split and balance math, exchange rates, storage, CSV) lives in a
separate Swift package, `Packages/SplitCore`. Its tests run with `swift test` on a Mac in under a second, without a simulator.

```
Packages/SplitCore
  Models        Trip, Participant, Expense, Split, Settlement, Currency
  Algorithms    SplitCalculator, BalanceCalculator, DebtSimplifier, TripStatistics
  Rates         FrankfurterClient, ExchangeRateService
  Persistence   TripRepository, FileTripRepository, TripDocument
  Export        CSVExporter
App
  App           AppDelegate, SceneDelegate, AppCoordinator, DependencyContainer
  Services      TripStore, TripFileService, DemoData
  DesignSystem  Theme and shared views (AvatarView, CardView, AdaptiveStackView...)
  Features      Trips, TripForm, TripDetail, ExpenseForm, Balances, Statistics, CurrencyPicker
```

Some decisions I made along the way:

- Money is `Decimal`, never `Double`, because floating point can't store cents exactly.
- When an amount doesn't divide evenly, the leftover cents go to the people with the largest remainders. So €100 split three ways is 33.34 + 33.33 + 33.33, and the parts always add up to the total.
- Debts are settled greedily, biggest debtor pays biggest creditor. That takes at most n − 1 transfers, and the result is the same every time.
- `ExchangeRateService` and `FileTripRepository` are actors. The service caches rates with a time limit and merges duplicate requests for the same pair.
- `TripStore` updates the UI right away and writes to disk one change at a time, so saves can't land out of order.
- Storage sits behind a `TripRepository` protocol, so sync (for example CloudKit) could be added later without touching the screens.
- The project builds with Swift 6 strict concurrency checking and has no data race warnings.

## Tests

- SplitCore (Swift Testing): money parsing and rounding, every split method, persistence and rate caching, with the HTTP client tested against a stubbed `URLProtocol`. There are also randomized tests on 500 random splits and 300 random trips. They check that splits always add up exactly, balances sum to zero, and the suggested transfers really settle the trip.
- App unit tests (Swift Testing): the view models, `TripStore`, import conflicts, cell layout with very long text, and a check that every English string has a Russian translation.
- UI tests (XCUITest): the main flows, from creating a trip to settling up, plus currency switching, sharing, and data surviving an app relaunch.

UI tests use in-memory storage and fixed exchange rates, so they don't depend on the network.

```sh
brew install xcodegen swiftlint
scripts/test.sh          # SplitCore, app unit tests and UI tests
LIVE_RATES=1 swift test --package-path Packages/SplitCore --filter LiveRates   # optional, hits the real API
```

## Running it

The Xcode project is generated from `project.yml` with XcodeGen and isn't committed.

```sh
xcodegen generate
open TripSplit.xcodeproj
```

You need Xcode 26. The app runs on iOS 17 and later.

To run on a device, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and put your Team ID
in it. The bundle id is set in `project.yml`.

Two launch arguments are handy during development: `-demoData` loads sample trips, and
`-route detail|balances|editExpense|stats|addExpense` opens a screen straight away.

## App Store files

- `scripts/appstore_screenshots.sh` takes screenshots in English and Russian on the 6.9" and 6.3" iPhone simulators and saves them to `fastlane/screenshots/`.
- `fastlane/metadata/` has the store listing text in both languages.
- `scripts/generate_promo_art.swift` makes the wide promo images in `fastlane/promo/` from the screenshots.
- `scripts/generate_icon.swift` draws the app icon.
- The privacy manifest is in `App/Resources/PrivacyInfo.xcprivacy`, and the policy is in [PRIVACY.md](PRIVACY.md). The app doesn't collect any data.

## Ideas for later

- Sharing a trip live between friends with CloudKit.
- Scanning receipts with the camera.
- A home screen widget that shows what you owe or are owed.
