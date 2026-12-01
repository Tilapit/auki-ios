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

    func testTheSheetFollowsTheFingerToTheListAndComesBackFromItAtTheCard() throws {
        let grabber = app.buttons["sheet-grabber"].firstMatch
        let start = CGPoint(x: screen.width / 2, y: grabber.frame.midY)
        // Pulled up with the finger to just under the top, slowly, and let go there: the list.
        Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x, y: 130), over: 0.9)])
        settle()
        XCTAssertLessThan(grabber.frame.minY, screen.height * 0.2, "Let go near the top, the sheet rests at the list")
        // The list is scrolled, and then the sheet is pulled down by its grabber, not by the list.
        app.scrollViews.firstMatch.swipeUp(velocity: .fast)
        settle()
        XCTAssertFalse(app.buttons["lead-card"].isHittable, "The card is scrolled out of view")
        let top = grabber.frame
        Touch.perform([Touch.line(from: CGPoint(x: top.midX, y: top.midY), to: CGPoint(x: top.midX, y: start.y), over: 0.9)])
        settle(1.6)
        XCTAssertGreaterThan(grabber.frame.minY, screen.height * 0.4, "Pulled back to where it was, it rests there")
        XCTAssertTrue(app.buttons["lead-card"].isHittable, "And it holds its card, not the middle of the list")
        XCTAssertGreaterThan(app.buttons["lead-card"].frame.minY, grabber.frame.minY)
        // The others' row says how many again, not how the list is ordered.
        XCTAssertTrue(app.buttons["others-row"].label.contains("apteekki"), app.buttons["others-row"].label)
    }

    func testASlowPullThatStopsShortGoesBackAndAFlickGoesOn() throws {
        let grabber = app.buttons["sheet-grabber"].firstMatch
        let rest = grabber.frame.minY
        // Less than half the way to the list, and held still before it is let go: it comes back where it was.
        var path = Touch.line(from: CGPoint(x: 201, y: rest + 11), to: CGPoint(x: 201, y: rest - 110), over: 0.6)
        for _ in 1...18 { path.append((path.last!.point, path.last!.at + 1.0 / 60)) }
        Touch.perform([path])
        settle()
        XCTAssertEqual(grabber.frame.minY, rest, accuracy: 2, "Let go short of half way, it comes back")
        // A quick pull of the same length goes on to the list.
        Touch.perform([Touch.line(from: CGPoint(x: 120, y: rest + 90), to: CGPoint(x: 120, y: rest - 60), over: 0.25)])
        settle()
        XCTAssertLessThan(grabber.frame.minY, screen.height * 0.2, "A flick goes on to the next place")
    }
}
