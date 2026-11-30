import CoreLocation
import XCTest

/// A finger on a pharmacy's sheet, in the Simulator: what no unit test can say. The sheet
/// opens at half the screen with the picked marker above it, a pull down closes it, its
/// content moves the sheet before it scrolls, and the map behind it can still be used.
///
/// Run on demand, never with the unit tests (`README.md`, "Tests"):
///
///     xcrun simctl privacy "iPhone 17" grant location io.github.tilapit.auki
///     xcodebuild test -project Auki.xcodeproj -scheme AukiUITests -destination 'platform=iOS Simulator,name=iPhone 17'
///
/// The app under test is the real one. It stands in Kamppi, Helsinki, and reads the real
/// tiles of the data host, so these tests need the network. They press nothing that leaves
/// the app: not the route, not the call.
@MainActor
final class PharmacySheetGestureTests: XCTestCase {
    /// Starts the app with the results on screen. `results`: where their sheet rests.
    private func launch(results: String = "card", _ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1689, longitude: 24.9316))
        let app = XCUIApplication()
        // A prescription from Finland, at home in Kamppi: no prescription banner between the card and the list.
        app.launchArguments = ["-autostart", "-detent", results, "-AppleLanguages", "(fi)", "-home", "FI"] + Afternoon.arguments + more
        app.launch()
        XCTAssertTrue(
            app.staticTexts["results-title"].waitForExistence(timeout: 30),
            "No results came. The app needs the location permission (the simctl line above this class) and the network."
        )
        return app
    }

    /// The sheets glide to their places in real time.
    private func settle() {
        Thread.sleep(forTimeInterval: 1.2)
    }

    private func screen(_ app: XCUIApplication) -> CGRect {
        app.windows.firstMatch.frame
    }

    /// Opens the sheet of the first pharmacy of the list and gives its name on the sheet. From
    /// the card, the list is one press away: "Muut lähellä".
    private func openFirstRow(_ app: XCUIApplication) -> XCUIElement {
        let row = app.buttons.matching(identifier: "pharmacy-row").firstMatch
        if !row.isHittable {
            app.buttons["others-row"].tap()
            settle()
        }
        row.tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "A press on a row opens the pharmacy's sheet")
        settle()
        return name
    }

    /// True when the sheet rests at half the screen: its first line stands just under the middle.
    private func atHalf(_ name: XCUIElement, _ app: XCUIApplication) -> Bool {
        let height = screen(app).height
        return name.frame.minY > height * 0.45 && name.frame.minY < height * 0.62
    }

    private func drag(_ element: XCUIElement, by distance: CGFloat) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)))
        settle()
    }

    func testARowOpensTheSheetAtHalfTheScreenWithThePickedMarkerAboveIt() {
        let app = launch()
        let name = openFirstRow(app)
        XCTAssertTrue(atHalf(name, app), "The sheet opens at half the screen: its name is at \(name.frame.minY) of \(screen(app).height)")

        // The map shows above it, with the picked pharmacy's marker in it.
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5), "The picked pharmacy has its marker")
        XCTAssertTrue(marker.isHittable, "The picked marker is in view")
        XCTAssertLessThan(marker.frame.maxY, name.frame.minY, "The picked marker stands above the sheet")
        XCTAssertGreaterThan(marker.frame.minY, 0)
        XCTAssertTrue(marker.label.hasPrefix(name.label), "It is the marker of the pharmacy the sheet names")

        // What the sheet is for is in view at this height, without pulling it up.
        let route = app.buttons["route"]
        XCTAssertTrue(route.isHittable, "The route button is in view at half the screen")
        XCTAssertLessThan(route.frame.maxY, screen(app).height)
    }

    func testFromTheOpenListTheResultsStepDownSoTheMapShowsAboveTheSheet() {
        // The results fully up, as after reading the list: they cover the map.
        let app = launch(results: "large")
        let name = openFirstRow(app)
        XCTAssertTrue(atHalf(name, app), "The name is at \(name.frame.minY) of \(screen(app).height)")
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5))
        XCTAssertTrue(marker.isHittable, "The map shows above the sheet, although the list was open")
        XCTAssertLessThan(marker.frame.maxY, name.frame.minY)
        // The results are under the sheet, not standing taller than it.
        XCTAssertFalse(app.buttons["others-row"].isHittable)
    }

    func testTheCardsRouteButtonOpensTheSameSheet() throws {
        let app = launch()
        let route = app.buttons["lead-route"]
        // In the small hours nothing nearby may be open: then the card has no route to offer.
        try XCTSkipUnless(route.exists, "No pharmacy nearby is open right now: the card has no route button")
        route.tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        XCTAssertTrue(atHalf(name, app))
        XCTAssertTrue(app.buttons["route"].isHittable)
        XCTAssertTrue(app.buttons["marker-picked"].isHittable)
    }

    func testAPullDownClosesItAndTheResultsAreThereAgainAtTheCard() {
        let app = launch()
        let name = openFirstRow(app)
        drag(name, by: 520)
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "A pull down closes the sheet")
        // Back at the results, at the card, with no pharmacy picked.
        XCTAssertTrue(app.buttons["lead-card"].isHittable)
        XCTAssertTrue(app.buttons["others-row"].isHittable)
        // The pharmacy stays picked: its marker keeps its ring (`PickedPharmacyTouchTests`).
        XCTAssertTrue(app.buttons["marker-picked"].exists)
    }

    func testAFingerOnTheContentMovesTheSheetBeforeAnythingScrolls() {
        let app = launch()
        let name = openFirstRow(app)
        XCTAssertTrue(atHalf(name, app))

        // Up: the sheet comes up whole. Had its content scrolled in place, the name would
        // have left by the sheet's upper edge and the marker would still show above it.
        drag(name, by: -360)
        XCTAssertLessThan(name.frame.minY, screen(app).height * 0.25, "The sheet is fully up")
        XCTAssertTrue(name.isHittable, "Its content is where it was in it: the name is the first line")
        XCTAssertFalse(app.buttons["marker-picked"].isHittable, "Fully up, the sheet covers the map")

        // Down again from the content's top: back to half the screen, still open.
        drag(name, by: 300)
        XCTAssertTrue(name.exists, "A pull down from fully up goes to half the screen first")
        XCTAssertTrue(atHalf(name, app), "The name is at \(name.frame.minY) of \(screen(app).height)")

        // And down once more: closed.
        drag(name, by: 520)
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
    }

    func testAnotherMarkerPressedWhileTheSheetIsUpChangesThePharmacy() throws {
        let app = launch()
        let name = openFirstRow(app)
        let first = name.label
        let top = name.frame.minY

        // A marker of another pharmacy, in the part of the map that shows above the sheet, clear of
        // the picked one. Pressed where it was read: an element found by its place in a list may be
        // another one when it is looked up again for the press.
        let screen = try MapScreen.read(app)
        let picked = try XCTUnwrap(screen.markers.first { $0.key == screen.picked }?.value)
        let others = screen.markersInView(top: 140).filter { $0.label != screen.picked && $0.frame.midY < top - 40 && !$0.label.hasPrefix(first) && hypot($0.frame.midX - picked.midX, $0.frame.midY - picked.midY) > 40 }
        let other = try XCTUnwrap(others.first, "No other pharmacy's marker shows above the sheet")
        tap(CGPoint(x: other.frame.midX, y: other.frame.midY))
        settle()

        XCTAssertNotEqual(name.label, first, "The sheet names the pharmacy that was pressed")
        XCTAssertTrue(screen.markers.keys.contains { $0.hasPrefix(name.label) }, name.label)
        XCTAssertTrue(atHalf(name, app), "The sheet stays at half the screen")
        XCTAssertTrue(app.buttons["marker-picked"].label.hasPrefix(name.label))
    }

    func testShowOnTheMapBringsItDownToHalfAndTheCloseButtonClosesIt() {
        // The second pharmacy of the results, with its sheet fully up from the start.
        let app = launch(["-select", "1", "-detail", "large"])
        // (`-select` waits a second after the results before it picks.)
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        settle()
        XCTAssertLessThan(name.frame.minY, screen(app).height * 0.25, "The sheet starts fully up")

        app.buttons["show-on-map"].tap()
        settle()
        XCTAssertTrue(atHalf(name, app), "The name is at \(name.frame.minY) of \(screen(app).height)")
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.isHittable)
        XCTAssertLessThan(marker.frame.maxY, name.frame.minY)

        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "The close button closes the sheet")
        XCTAssertTrue(app.buttons["lead-card"].isHittable)
    }

    // MARK: One movement: the sheet's

    /// A tap at a point of the screen.
    private func tap(_ point: CGPoint) {
        Touch.perform([[(point, 0), (point, 0.08)]])
    }

    /// The point of the map above the sheet that is farthest from every marker.
    private func bareMap(_ screen: MapScreen) throws -> CGPoint {
        var best: (point: CGPoint, distance: CGFloat)?
        for y in stride(from: CGFloat(150), through: screen.sheetTop - 30, by: 12) {
            for x in stride(from: CGFloat(40), through: screen.size.width - 80, by: 12) {
                let point = CGPoint(x: x, y: y)
                let distance = screen.markers.values.map { hypot($0.midX - x, $0.midY - y) }.min() ?? .infinity
                if distance > best?.distance ?? 0 { best = (point, distance) }
            }
        }
        let found = try XCTUnwrap(best)
        try XCTSkipUnless(found.distance > 40, "Markers everywhere: no bare map to tap")
        return found.point
    }

    private func assertSameMap(_ a: MapScreen, _ b: MapScreen, _ what: String) {
        for (label, frame) in a.markers where label != a.picked && label != b.picked {
            guard let other = b.markers[label] else { continue }
            XCTAssertLessThan(hypot(frame.midX - other.midX, frame.midY - other.midY), 2, "\(what): \(label)")
        }
        if let dot = a.dot, let other = b.dot { XCTAssertLessThan(hypot(dot.midX - other.midX, dot.midY - other.midY), 2, "\(what): the position") }
    }

    /// Brings the map out with a pinch, when few markers show above the sheet.
    private func bringOut(_ app: XCUIApplication) throws {
        settle()
        let screen = try MapScreen.read(app)
        guard screen.markersInView(top: 140).count < 6 else { return }
        let low = CGPoint(x: screen.size.width / 2, y: screen.sheetTop - 90)
        Touch.perform(Touch.pinch(CGPoint(x: low.x - 90, y: low.y - 10), CGPoint(x: low.x + 90, y: low.y + 10), by: 0.4, over: 0.5))
        settle()
    }

    /// The results as the app itself frames them, which MapKit would frame anew whenever a sheet covers more or less of the map.
    func testFromTheFirstFramingThePharmacyOfTheCardOpensAndClosesWithTheMapStandingStill() throws {
        let app = launch()
        settle()
        let before = try MapScreen.read(app)
        let route = app.buttons["lead-route"]
        XCTAssertTrue(route.exists, "The nearest pharmacy is open at three in the afternoon")
        route.tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        let opened = try MapScreen.read(app)
        let marker = try XCTUnwrap(before.markers.first { $0.key == opened.picked }?.value, "The nearest pharmacy's marker is in the first view")
        if marker.midY < before.size.height * 0.47 - 52 {
            assertSameMap(before, opened, "It shows above its sheet: the map stands still")
        } else {
            XCTAssertLessThan(try XCTUnwrap(opened.markers[opened.picked ?? ""]).midY, opened.sheetTop - 20, "It stands above its sheet")
        }
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        let closed = try MapScreen.read(app)
        assertSameMap(opened, closed, "Closed, the map stands still")
        XCTAssertEqual(closed.sheetTop, before.sheetTop, accuracy: 2, "And the results' sheet is where it was")
    }

    func testAMarkerInViewOpensAndClosesWithTheMapStandingStill() throws {
        let app = launch()
        try bringOut(app)
        let before = try MapScreen.read(app)
        // In view above where the pharmacy's sheet will be, at half the screen.
        let half = before.size.height * 0.47
        let marker = try XCTUnwrap(before.markersInView(top: 140).first { $0.frame.midY < half - 60 }, "No marker shows in the upper half")
        tap(CGPoint(x: marker.frame.midX, y: marker.frame.midY))
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        let opened = try MapScreen.read(app)
        assertSameMap(before, opened, "Opened, the map stands still")

        // A tap on bare map, off every marker, closes it as a pull down does.
        tap(try bareMap(opened))
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "A tap off the markers closes the pharmacy's sheet")
        settle()
        let closed = try MapScreen.read(app)
        assertSameMap(opened, closed, "Closed, the map stands still")
        XCTAssertNotNil(closed.picked, "The pharmacy stays picked")
        // The results are at their card again, not scrolled to a row of the list.
        XCTAssertTrue(app.buttons["lead-card"].isHittable, "The card leads the results")
        XCTAssertGreaterThan(app.buttons["lead-card"].frame.minY, closed.sheetTop)
        // And a tap off the markers with no sheet up does nothing.
        tap(try bareMap(closed))
        settle()
        assertSameMap(closed, try MapScreen.read(app), "Tapped with no pharmacy's sheet up, the map stands still")
    }

    func testAMarkerThatWouldBeUnderTheSheetMovesTheMapJustEnough() throws {
        let app = launch()
        try bringOut(app)
        let before = try MapScreen.read(app)
        let half = before.size.height * 0.47
        // One that shows above the results' sheet and would be under the pharmacy's: the lowest one
        // in view, brought down to the results' edge with a pan that begins on it.
        let edge = before.sheetTop - 45
        try XCTSkipUnless(edge > half + 10, "The results' sheet stands as high as a pharmacy's")
        let lowest = try XCTUnwrap(before.markersInView(top: 140).last, "No marker shows above the sheet")
        let start = CGPoint(x: lowest.frame.midX, y: lowest.frame.midY)
        if start.y < edge - 5 {
            Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x, y: edge), over: 0.6)])
            settle()
        }
        let panned = try MapScreen.read(app)
        let marker = try XCTUnwrap(panned.markersInView(top: 140).last { $0.frame.midY > half }, "No marker shows between the two sheets' edges")
        tap(CGPoint(x: marker.frame.midX, y: marker.frame.midY))
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        let opened = try MapScreen.read(app)
        let moved = try XCTUnwrap(opened.markers[marker.label] ?? opened.markers.first { $0.key == opened.picked }?.value)
        XCTAssertLessThan(moved.midY, opened.sheetTop - 20, "The picked marker stands above its sheet")
        for (label, frame) in panned.markers where label != marker.label && label != opened.picked {
            guard let now = opened.markers[label] else { continue }
            XCTAssertEqual(now.midX, frame.midX, accuracy: 2, "Only up or down, at the same scale: \(label)")
        }
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        assertSameMap(opened, try MapScreen.read(app), "Closed, the map stays where it was")
    }
}
