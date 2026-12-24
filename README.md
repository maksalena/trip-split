# TripSplit ✈️

**Split trip expenses with friends — offline, in any currency, with the fewest possible payments.**

A native iOS app written in **Swift 6 + UIKit, 100% programmatic UI (no storyboards)**, built around a
pure-Swift domain package that is fully unit-tested.

<p align="center">
  <img src="docs/screenshots/01-list.png" width="18%" />
  <img src="docs/screenshots/02-detail.png" width="18%" />
  <img src="docs/screenshots/03-balances.png" width="18%" />
  <img src="docs/screenshots/04-editExpense.png" width="18%" />
  <img src="docs/screenshots/05-stats.png" width="18%" />
</p>

## Features

- **Trips & participants:** emoji, base currency, add/rename people (people used in expenses can't be deleted by accident).
- **Four ways to split:** equally, exact amounts, percentages and shares, with a live per-person preview and validation.
- **Multi-currency:** live ECB reference rates (free [Frankfurter](https://frankfurter.dev) API), on-disk cache, offline fallback to the last saved rate, manual override.
- **Settle up:** per-person balances and the *minimum* set of payments that settles everyone. Record full or partial payments, swipe to undo, share a text summary to a group chat.
- **Statistics:** spending by category, by day (tap a bar) and by person.
- **Share & export:** send a whole trip as a `.tripsplit` file (AirDrop/Messages/Files, opens straight into the app, with conflict handling), or export a CSV for Numbers/Excel.
- **Private by design:** no accounts, no server, no analytics. Data stays on the device with iOS Data Protection.
- **Polished:** Dynamic Type up to the largest accessibility sizes (layouts adapt), VoiceOver labels, dark mode, haptics, English and Russian (with proper plural rules).

## Architecture

```
TripSplit
├── Packages/SplitCore        Pure Swift, no UIKit — runs `swift test` on macOS in <1 s
│   ├── Models                Trip, Participant, Expense, Split, Settlement, Currency
│   ├── Algorithms            SplitCalculator, BalanceCalculator, DebtSimplifier, TripStatistics
│   ├── Rates                 FrankfurterClient, ExchangeRateService (actor: cache, TTL, request coalescing)
│   ├── Persistence           TripRepository protocol, FileTripRepository (actor), versioned TripDocument
│   └── Export                CSVExporter (RFC 4180, formula-injection safe)
└── App                       UIKit, MVVM + Coordinator
    ├── App                   AppDelegate, SceneDelegate, AppCoordinator, DependencyContainer
    ├── Services              TripStore (@MainActor, Combine), TripFileService, DemoData
    ├── DesignSystem          Theme, reusable cells/views (AvatarView, CardView, AdaptiveStackView…)
    └── Features              Trips · TripForm · TripDetail · ExpenseForm · Balances · Statistics · CurrencyPicker
```

**Key decisions**

| Decision | Why |
|---|---|
| Money is `Decimal`, never `Double` | Floating-point can't represent cents exactly |
| Largest-remainder rounding | €100 / 3 = 33.34 + 33.33 + 33.33: shares always sum to the total, no cent lost or created |
| Greedy debt simplification | At most *n − 1* payments; deterministic for equal amounts |
| Domain in a separate SPM package | Business rules are testable without a simulator and reusable (e.g. a future widget) |
| `TripRepository` protocol | Swap in CloudKit sync without touching UI code |
| `TripStore` serial write chain | UI updates instantly; disk writes can never land out of order |
| Coordinator owns navigation | View controllers don't know about each other; easy deep links (`-route`) |
| Swift 6 strict concurrency | Actors for I/O and caches, `@MainActor` UI, zero data-race warnings |

## Testing

| Suite | What it covers |
|---|---|
| **SplitCore** (Swift Testing) | Money parsing/rounding, every split method, **property-based tests** (800 random trips: splits always sum exactly, balances sum to zero, suggested payments always settle the trip), persistence & lossless date round-trips, rate caching/TTL/offline/coalescing, HTTP client via `URLProtocol` stub, CSV |
| **App unit tests** (Swift Testing) | View models (trip form, expense form, balances, detail, statistics), TripStore ordering & publishing, import conflicts, translation completeness |
| **UI tests** (XCUITest) | Create trip, validation, add/edit/delete expense, exact split, currency switch and rate loading, settle up everyone, statistics, sharing, **persistence across relaunch** |

```sh
brew install xcodegen swiftlint
scripts/test.sh                              # core + app + UI tests
LIVE_RATES=1 swift test --package-path Packages/SplitCore --filter LiveRates   # optional real-API check
```

UI tests run on in-memory storage with a fixed-rate provider (`-uiTesting`/`-demoData`), so they are deterministic and never touch the network.

## Getting started

```sh
xcodegen generate        # project.yml is the source of truth; the .xcodeproj isn't committed
open TripSplit.xcodeproj
```

Requirements: Xcode 26, iOS 17+.
Handy launch arguments: `-demoData` (sample trips) and `-route detail|balances|editExpense|stats|addExpense`.

## App Store

- `scripts/appstore_screenshots.sh` renders 6.9" screenshots for every language into `fastlane/screenshots/<locale>/` (fastlane `deliver` layout) and refreshes the README previews.
- `fastlane/metadata/<locale>/`: App Store listing texts (name, subtitle, description, keywords, promo text, release notes, URLs) in English and Russian.
- `scripts/generate_icon.swift` renders the 1024 px icon as an opaque PNG (App Store rejects icons with alpha).
- `App/Resources/PrivacyInfo.xcprivacy`: privacy manifest (no tracking, no collected data).
- [PRIVACY.md](PRIVACY.md): privacy policy for the App Store listing. "Data Not Collected" applies.
- Signing: `cp Config/Local.xcconfig.example Config/Local.xcconfig` and put your Team ID there (the file is git-ignored). Set your bundle id in `project.yml`.

## Roadmap

- Real-time sync between friends via CloudKit shared databases (`CKShare`) behind the existing `TripRepository`.
- Receipt scanning (VisionKit and on-device text recognition).
- Home-screen widget showing "you owe / you are owed".
