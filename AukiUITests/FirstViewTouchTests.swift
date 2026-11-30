import CoreLocation
import XCTest

/// The first view under a finger, in the Simulator: the card leads and opens its pharmacy in
/// full, the others are one row under it, and the sheet leaves the map most of the screen. Run
/// on demand with the other touch tests (`README.md`, "Tests"): the app is the real one,
/// standing in Kamppi.
@MainActor
final class FirstViewTouchTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1689, longitude: 24.9316))
        app = XCUIApplication()
        app.launchArguments = ["-autostart", "-AppleLanguages", "(fi)", "-home", "FI"] + Afternoon.arguments
        app.launch()
        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the location permission and the network.")
        settle(2)
    }

    private func settle(_ seconds: Double = 1.2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private var screen: CGRect { app.windows.firstMatch.frame }

    func testTheAppOpensAtTheCardWithTheOthersAsOneRowAndTheMapAboveThem() throws {
        let card = app.buttons["lead-card"]
        // In the small hours nothing nearby may be open: the card then is the one that opens first, and still leads.
        XCTAssertTrue(card.isHittable, "The card leads the sheet")
        let others = app.buttons["others-row"]
        XCTAssertTrue(others.isHittable, "The others are one row under the card")
        XCTAssertTrue(others.label.range(of: #"^(Muut lähellä|Lähimmät apteekit), \d+ apteekkia?$"#, options: .regularExpression) != nil, "The row says how many: \(others.label)")
        XCTAssertLessThan(card.frame.maxY, others.frame.maxY)
        XCTAssertGreaterThan(app.buttons.matching(identifier: "pharmacy-row").firstMatch.frame.midY, screen.height, "The list is under the screen's edge, not in the first view")

        // The sheet starts lower than half the screen: the map has the larger part.
        let grabber = app.buttons["sheet-grabber"].firstMatch
        XCTAssertTrue(grabber.isHittable, "The grabber is there to be seen and pressed")
        XCTAssertGreaterThan(grabber.frame.minY, screen.height * 0.5, "The sheet's edge is at \(grabber.frame.minY) of \(screen.height)")
        // And it ends under the row, not through the list's first pharmacy.
        XCTAssertLessThan(screen.height - others.frame.maxY, 40)

        // The bar over the map says where and how many, and holds the ways to another place and to new results.
        XCTAssertTrue(app.staticTexts["results-title"].isHittable)
        XCTAssertTrue(app.staticTexts["results-title"].label.range(of: #"auki klo"#, options: .regularExpression) != nil, app.staticTexts["results-title"].label)
        XCTAssertTrue(app.buttons["search-elsewhere"].isHittable)
        XCTAssertTrue(app.buttons["refresh"].isHittable)
        XCTAssertLessThan(app.buttons["refresh"].frame.maxY, grabber.frame.minY)
    }

    func testAPressAnywhereOnTheCardOpensItsPharmacyInFull() throws {
        let card = app.buttons["lead-card"]
        // Read now: under a sheet that is fully up, the card is out of reach.
        let label = card.label
        XCTAssertTrue(label.hasPrefix("Näytä tiedot: "), label)
        // On the name, in the card's upper left, where no button of the card's own is.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "A press on the card opens its pharmacy")
        settle()
        XCTAssertLessThan(name.frame.minY, screen.height * 0.25, "Fully up: the name is at \(name.frame.minY) of \(screen.height)")
        XCTAssertTrue(label.hasSuffix(name.label), "It is the card's pharmacy: \(label) / \(name.label)")

        // Closed, the results are at the card again.
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["others-row"].isHittable)

        // On the status line, lower in the card, and to the right of the name: the same.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.2)).tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5), "A press on how far it is opens the pharmacy too")
        settle()
        XCTAssertLessThan(name.frame.minY, screen.height * 0.25)
    }

    func testTheCardsOwnRouteButtonStillOpensThePharmacyAtHalfTheScreen() throws {
        let route = app.buttons["lead-route"]
        try XCTSkipUnless(route.exists, "No pharmacy nearby is open right now: the card has no route button")
        route.tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        XCTAssertGreaterThan(name.frame.minY, screen.height * 0.45, "At half the screen, with the route above it: the name is at \(name.frame.minY)")
        XCTAssertTrue(app.buttons["marker-picked"].isHittable)
    }

    func testTheOthersRowOpensTheListAndTheGrabberBringsTheCardBack() throws {
        let others = app.buttons["others-row"]
        others.tap()
        settle()
        let row = app.buttons.matching(identifier: "pharmacy-row").firstMatch
        XCTAssertLessThan(row.frame.maxY, screen.height * 0.5, "A press on the row opens the list")
        let grabber = app.buttons["sheet-grabber"].firstMatch
        XCTAssertLessThan(grabber.frame.minY, screen.height * 0.2, "The sheet is fully up")
        XCTAssertEqual(grabber.label, "Näytä vähemmän")

        grabber.tap()
        settle()
        XCTAssertGreaterThan(grabber.frame.minY, screen.height * 0.5, "A press on the grabber brings the card back")
        XCTAssertEqual(grabber.label, "Näytä lisää")
        XCTAssertGreaterThan(row.frame.midY, screen.height, "The list is under the screen's edge again")
        XCTAssertTrue(app.buttons["lead-card"].isHittable)
    }

    func testAPullDownShowsTheHeadAloneAndAPullUpTheList() throws {
        let grabber = app.buttons["sheet-grabber"].firstMatch
        let start = grabber.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let top = grabber.frame.minY
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 200)))
        settle()
        XCTAssertGreaterThan(grabber.frame.minY, top + 80, "A pull down gives the map more room")
        XCTAssertFalse(app.buttons["others-row"].isHittable, "At its lowest the sheet shows the card's head alone")
        XCTAssertTrue(app.buttons["lead-card"].exists)

        let low = grabber.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        low.press(forDuration: 0.1, thenDragTo: low.withOffset(CGVector(dx: 0, dy: -600)))
        settle()
        XCTAssertLessThan(grabber.frame.minY, screen.height * 0.2, "A long pull up opens the list")
        XCTAssertLessThan(app.buttons.matching(identifier: "pharmacy-row").firstMatch.frame.maxY, screen.height * 0.6)
    }
}
