import XCTest

final class TripsFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    func testEmptyStateThenCreateTrip() {
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 5))
        let create = app.buttons["trips.empty.create"]
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()

        let name = app.textFields["tripForm.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Lisbon")
        app.textFields["tripForm.participant.0"].tap()
        app.textFields["tripForm.participant.0"].typeText("Anna")
        app.textFields["tripForm.participant.1"].tap()
        app.textFields["tripForm.participant.1"].typeText("Ben")
        app.buttons["tripForm.save"].tap()

        // Lands on the new trip, then back to the list which now has the trip.
        XCTAssertTrue(app.navigationBars["✈️ Lisbon"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.cells["trip.cell.Lisbon"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["trips.empty.create"].isHittable)
    }

    func testDuplicateNamesShowValidationAlert() {
        app.buttons["trips.add"].tap()
        let name = app.textFields["tripForm.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Rome")
        app.textFields["tripForm.participant.0"].tap()
        app.textFields["tripForm.participant.0"].typeText("Anna")
        app.textFields["tripForm.participant.1"].tap()
        app.textFields["tripForm.participant.1"].typeText("anna")
        app.buttons["tripForm.save"].tap()
        XCTAssertTrue(app.alerts["Check the trip"].waitForExistence(timeout: 5))
    }
}

final class TripDetailUITests: XCTestCase {
    func testDemoTripDetailAndDeleteExpense() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let lisbon = app.cells["trip.cell.Lisbon"]
        XCTAssertTrue(lisbon.waitForExistence(timeout: 5))
        lisbon.tap()
        let total = app.staticTexts["detail.total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertEqual(total.label, "€995.65")

        let groceries = app.cells["expense.cell.Groceries"]
        XCTAssertTrue(groceries.waitForExistence(timeout: 5))
        groceries.swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["€941.30"].waitForExistence(timeout: 5))
    }

    func testDeleteTripFromMenuReturnsToList() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.cells["trip.cell.Lisbon"].tap()
        app.buttons["detail.menu"].tap()
        app.buttons["Delete trip"].tap()
        app.sheets.buttons["Delete"].tap()
        XCTAssertTrue(app.cells["trip.cell.Ski weekend"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.cells["trip.cell.Lisbon"].exists)
    }
}

extension XCUIApplication {
    /// Swipes up until the element exists and is hittable (lists create cells lazily).
    func scrollTo(_ element: XCUIElement, maxSwipes: Int = 6) -> XCUIElement {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            swipeUp()
            swipes += 1
        }
        return element
    }
}

extension XCUIElement {
    /// Label with non-breaking spaces (used by currency formatters) normalized to regular spaces.
    var plainLabel: String { label.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ") }
}

final class ExpenseFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    func testAddEqualExpenseUpdatesTotal() {
        app.cells["trip.cell.Ski weekend"].tap()
        app.buttons["detail.addExpense"].tap()
        let amount = app.textFields["expenseForm.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.typeText("42")
        app.textFields["expenseForm.title"].tap()
        app.textFields["expenseForm.title"].typeText("Fondue")
        XCTAssertEqual(app.staticTexts["expenseForm.splitStatus"].plainLabel, "CHF 21.00 per person")
        app.buttons["expenseForm.save"].tap()
        XCTAssertTrue(app.cells["expense.cell.Fondue"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["detail.total"].plainLabel, "CHF 200.00")
    }

    func testExactSplitMustAddUpBeforeSaving() {
        app.cells["trip.cell.Ski weekend"].tap()
        app.buttons["detail.addExpense"].tap()
        let amount = app.textFields["expenseForm.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.typeText("100")
        app.toolbars.buttons["Done"].firstMatch.tap()
        app.buttons["Amounts"].tap()
        // Prefilled with an equal split: valid right away.
        XCTAssertEqual(app.staticTexts["expenseForm.splitStatus"].plainLabel, "Everything is assigned ✓")
        let annaField = app.textFields["split.value.Anna"]
        annaField.tap()
        annaField.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        annaField.typeText("30")
        XCTAssertEqual(app.staticTexts["expenseForm.splitStatus"].plainLabel, "CHF 20.00 left to assign")
        app.buttons["expenseForm.save"].tap()
        XCTAssertTrue(app.alerts["Can't save yet"].waitForExistence(timeout: 5))
    }

    func testEditAndDeleteExpense() {
        app.cells["trip.cell.Lisbon"].tap()
        XCTAssertTrue(app.staticTexts["detail.total"].waitForExistence(timeout: 5))
        app.scrollTo(app.cells["expense.cell.Airport taxi"]).tap()
        let title = app.textFields["expenseForm.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        app.swipeUp()
        app.cells["expenseForm.delete"].tap()
        app.sheets.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["detail.total"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.cells["expense.cell.Airport taxi"].exists)
        XCTAssertEqual(app.staticTexts["detail.total"].label, "€957.15")
    }
}

final class BalancesUITests: XCTestCase {
    func testSettleUpEveryone() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.cells["trip.cell.Lisbon"].tap()
        let balances = app.buttons["detail.balances"]
        XCTAssertTrue(balances.waitForExistence(timeout: 5))
        balances.tap()
        for (from, to) in [("David", "Anna"), ("Ben", "Anna"), ("Chloé", "Anna")] {
            let pay = app.buttons["transfer.pay.\(from).\(to)"]
            XCTAssertTrue(pay.waitForExistence(timeout: 5), "missing transfer \(from) → \(to)")
            pay.tap()
            app.alerts.buttons["Record"].tap()
        }
        XCTAssertTrue(app.cells["balances.allSettled"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.cells.matching(NSPredicate(format: "identifier BEGINSWITH 'payment.'")).count, 4)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Everyone is settled up"].waitForExistence(timeout: 5))
    }
}

final class ExchangeRateUITests: XCTestCase {
    func testSwitchingCurrencyLoadsRate() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.cells["trip.cell.Ski weekend"].tap()
        app.buttons["detail.addExpense"].tap()
        let amount = app.textFields["expenseForm.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        amount.typeText("100")
        app.buttons["expenseForm.currency"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("EUR")
        app.cells["currency.EUR"].tap()
        // Fixed test provider: 1 EUR = 1/1.07 CHF = 0.934579 CHF
        let rate = app.textFields["expenseForm.rate"]
        XCTAssertTrue(rate.waitForExistence(timeout: 5))
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '0.934579'"), object: rate)
        XCTAssertEqual(XCTWaiter().wait(for: [loaded], timeout: 5), .completed)
        XCTAssertEqual(app.staticTexts["expenseForm.converted"].plainLabel, "≈ CHF 93.46")
        XCTAssertTrue(app.staticTexts["expenseForm.rate.info"].label.contains("ECB"))
    }
}

final class StatisticsUITests: XCTestCase {
    func testOpenStatisticsFromMenuAndTapBar() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.cells["trip.cell.Lisbon"].tap()
        app.buttons["detail.menu"].tap()
        app.buttons["Statistics"].tap()
        XCTAssertTrue(app.staticTexts["stats.total"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["stats.total"].plainLabel, "€995.65")
        XCTAssertTrue(app.otherElements["Lodging, €640.00, 64%"].waitForExistence(timeout: 5)
                      || app.staticTexts["Lodging"].waitForExistence(timeout: 5))
        app.swipeUp()
        let caption = app.staticTexts["stats.daily.caption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 5))
        // First day = apartment €640 + airport taxi €38.50.
        let bars = app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH '€678.50'"))
        XCTAssertTrue(bars.firstMatch.waitForExistence(timeout: 5))
        bars.firstMatch.tap()
        XCTAssertTrue(caption.plainLabel.hasSuffix("€678.50"))
    }

    func testShareMenuOffersFileAndCSV() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.cells["trip.cell.Lisbon"].tap()
        app.buttons["detail.menu"].tap()
        XCTAssertTrue(app.buttons["Share trip file"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Export to spreadsheet (CSV)"].waitForExistence(timeout: 5))
        app.buttons["Share trip file"].tap()
        // The system share sheet appears.
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 5)
                      || app.navigationBars["UIActivityContentView"].waitForExistence(timeout: 2))
    }
}

final class PersistenceUITests: XCTestCase {
    func testTripSurvivesRelaunch() {
        let directory = NSTemporaryDirectory() + "ts-persist-\(UUID().uuidString)"
        let arguments = ["-storageDirectory", directory, "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        app.buttons["trips.empty.create"].tap()
        let name = app.textFields["tripForm.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.typeText("Kyoto")
        app.textFields["tripForm.participant.0"].tap()
        app.textFields["tripForm.participant.0"].typeText("Yuki")
        app.buttons["tripForm.save"].tap()
        XCTAssertTrue(app.buttons["detail.addExpense"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home) // triggers the background flush
        sleep(1)
        app.terminate()

        app.launch()
        XCTAssertTrue(app.cells["trip.cell.Kyoto"].waitForExistence(timeout: 5), "trip must be loaded from disk")
    }
}
