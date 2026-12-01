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

    func testTheCardsRowsWaitUnderTheWayToTheListAndAPullUpShowsThem() throws {
        let next = app.buttons["next-open"]
        XCTAssertFalse(next.exists, "In the first view the way to the list lies over the card's row")
        XCTAssertTrue(app.buttons["lead-route"].isHittable)
        XCTAssertLessThan(app.buttons["lead-route"].frame.maxY, app.buttons["others-row"].frame.minY, "The card's buttons, then the way to the list")
        let grabber = app.buttons["sheet-grabber"].firstMatch
        grabber.tap()
        settle()
        XCTAssertTrue(next.isHittable, "One place up \"Ei varastossa? Seuraava auki\" is in view")
        XCTAssertTrue(app.buttons["others-row"].isHittable)
        XCTAssertLessThan(next.frame.maxY, app.buttons["others-row"].frame.midY, "And the way to the list after it")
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
        XCTAssertTrue(app.buttons["lead-card"].isHittable, "From the card")
        XCTAssertTrue(app.buttons.matching(identifier: "pharmacy-row").firstMatch.isHittable, "To the list")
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

    // MARK: Half the screen, between the card and the list

    /// A finger that pulls the sheet slowly from one height of the screen to another and stands still before it lifts.
    private func pull(from: CGFloat, to: CGFloat, x: CGFloat = 201, over seconds: Double = 0.8) {
        var path = Touch.line(from: CGPoint(x: x, y: from), to: CGPoint(x: x, y: to), over: seconds)
        for _ in 1...18 { path.append((path.last!.point, path.last!.at + 1.0 / 60)) }
        Touch.perform([path])
        settle(1.4)
    }

    private var edge: CGFloat { get throws { try MapScreen.read(app).sheetTop } }

    /// The sheet stands at half the screen, where the system's medium place is: a little more than half of it is the sheet's.
    private func assertAtHalf(_ what: String, line: UInt = #line) throws {
        let top = try edge
        XCTAssertEqual(top / screen.height, 0.475, accuracy: 0.02, "\(what): at half the screen. The edge is at \(top) of \(screen.height)", line: line)
        XCTAssertTrue(app.buttons["lead-card"].isHittable, "\(what): with the card in it", line: line)
        XCTAssertGreaterThan(app.buttons["lead-card"].frame.minY, top, "\(what): the card from its upper edge", line: line)
    }

    func testASlowPullFromTheCardStopsAtHalfAndAShortOneGoesBack() throws {
        let card = try edge
        let half = screen.height * 0.475
        XCTAssertGreaterThan(card - half, 60, "The first view is as it was: the sheet starts at its card, well under half the screen")
        // Less than half the way there, and held still: it comes back where it was.
        pull(from: card + 11, to: card + 11 - (card - half) * 0.35)
        XCTAssertEqual(try edge, card, accuracy: 2, "Let go short of half the way to the stop, it comes back")
        // To a little short of the stop, and to a little past it.
        for part in [0.8, 1.3] {
            pull(from: card + 11, to: card + 11 - (card - half) * part)
            try assertAtHalf("Pulled \(part) of the way")
            // The card's row and the others' under it, which still says how many and opens the list.
            XCTAssertTrue(app.buttons["next-open"].isHittable, "The card's row is in view")
            XCTAssertTrue(app.buttons["others-row"].label.contains("apteekki"), app.buttons["others-row"].label)
            // And down again.
            pull(from: half + 11, to: card + 11)
            XCTAssertEqual(try edge, card, accuracy: 2, "Pulled down to the card, it rests there")
        }
        // By the card itself, not by the grabber, and let go while the finger still moves, slowly.
        Touch.perform([Touch.line(from: CGPoint(x: 120, y: card + 100), to: CGPoint(x: 120, y: card + 100 - (card - half)), over: 1.2)])
        settle()
        try assertAtHalf("Pulled by the card")
    }

    func testFromHalfTheSheetGoesUpToTheListAndFromTheListSlowlyDownToHalf() throws {
        let card = try edge
        let half = screen.height * 0.475
        pull(from: card + 11, to: half + 11)
        try assertAtHalf("From the card")
        pull(from: half + 11, to: 110)
        XCTAssertLessThan(try edge, screen.height * 0.2, "Pulled on to the top, it rests at the list")
        // Scrolled, and pulled down by its grabber to the middle of the screen. (The stop reaches
        // 40 points under half and as far over it: the card's own place is 83 points under it in Kamppi.)
        app.scrollViews.firstMatch.swipeUp(velocity: .fast)
        settle()
        XCTAssertFalse(app.buttons["lead-card"].isHittable, "The card is scrolled out of view")
        pull(from: try edge + 11, to: half - 20)
        try assertAtHalf("From the list")
        XCTAssertTrue(app.buttons["others-row"].label.contains("apteekki"), "The row says how many again: \(app.buttons["others-row"].label)")
        // The row opens the list from here too.
        app.buttons["others-row"].tap()
        settle()
        XCTAssertLessThan(try edge, screen.height * 0.2, "A press on the row opens the list")
    }

    func testAFlickFromTheCardGoesOn() throws {
        let card = try edge
        Touch.perform([Touch.line(from: CGPoint(x: 120, y: card + 90), to: CGPoint(x: 120, y: card - 60), over: 0.25)])
        settle()
        let top = try edge
        XCTAssertLessThan(top, screen.height * 0.52, "A quick pull goes on, to half the screen or to the list: \(top)")
    }

    func testAPressOnTheGrabberGoesOnePlaceUpAtATime() throws {
        let card = try edge
        let grabber = app.buttons["sheet-grabber"].firstMatch
        grabber.tap()
        settle()
        try assertAtHalf("A press on the grabber at the card")
        XCTAssertEqual(grabber.label, "Näytä lisää")
        grabber.tap()
        settle()
        XCTAssertLessThan(try edge, screen.height * 0.2, "A press at half opens the list")
        XCTAssertEqual(grabber.label, "Näytä vähemmän")
        grabber.tap()
        settle()
        XCTAssertEqual(try edge, card, accuracy: 2, "And one at the list brings the card back")
    }

    func testAtHalfTheMapCanBeUsedAndAPharmacyOpensAndClosesOverItWithTheMapStandingStill() throws {
        let card = try edge
        let half = screen.height * 0.475
        pull(from: card + 11, to: half + 11)
        try assertAtHalf("From the card")
        let before = try MapScreen.read(app)
        XCTAssertFalse(before.markersInView(top: 110).isEmpty, "Markers show above the sheet at half the screen")

        // A marker above the sheet, pressed.
        let marker = try XCTUnwrap(before.markersInView(top: 110).first)
        Touch.perform([[(CGPoint(x: marker.frame.midX, y: marker.frame.midY), 0), (CGPoint(x: marker.frame.midX, y: marker.frame.midY), 0.08)]])
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        let opened = try MapScreen.read(app)
        XCTAssertLessThan(try XCTUnwrap(opened.markers[opened.picked ?? ""]).midY, opened.sheetTop - 20, "Its marker stands above its details")
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        let closed = try MapScreen.read(app)
        let moved = opened.change(to: closed).moved
        XCTAssertLessThan(moved, 2, "Closed, the map stands still")

        // A pan of the map above the sheet.
        let start = CGPoint(x: screen.width / 2, y: 190)
        Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x - 60, y: start.y + 40), over: 0.4)])
        settle()
        XCTAssertGreaterThan(closed.change(to: try MapScreen.read(app)).moved, 20, "The map pans under a finger, with the sheet at half the screen")
    }
}
