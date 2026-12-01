import CoreLocation
import XCTest

/// A finger on a pharmacy's details, in the Simulator: what no unit test can say. They take the
/// list's place in the one sheet, with the picked marker above it, a pull down closes them, their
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

    /// Opens the details of the first pharmacy of the list and gives its name in them. From
    /// the card, the list is one press away: "Muut lähellä".
    private func openFirstRow(_ app: XCUIApplication) -> XCUIElement {
        let row = app.buttons.matching(identifier: "pharmacy-row").firstMatch
        if !row.isHittable {
            app.buttons["others-row"].tap()
            settle()
        }
        row.tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "A press on a row opens the pharmacy's details")
        settle()
        return name
    }

    /// True when the sheet rests with the map above it: its first line stands at about the middle.
    private func atFold(_ name: XCUIElement, _ app: XCUIApplication) -> Bool {
        let height = screen(app).height
        return name.frame.minY > height * 0.38 && name.frame.minY < height * 0.75
    }

    /// The marker of the pharmacy the card leads with, pressed on the map.
    private func pressLeadMarker(_ app: XCUIApplication) throws -> XCUIElement {
        let lead = String(app.buttons["lead-card"].label.dropFirst("Näytä tiedot: ".count))
        let screen = try MapScreen.read(app)
        let marker = try XCTUnwrap(screen.markers.first { $0.key.hasPrefix(lead) && $0.value.midY < screen.sheetTop - 20 }, "The card's pharmacy has its marker in the first view")
        tap(CGPoint(x: marker.value.midX, y: marker.value.midY))
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        XCTAssertEqual(name.label, lead)
        return name
    }

    private func drag(_ element: XCUIElement, by distance: CGFloat) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)))
        settle()
    }

    func testARowOpensTheDetailsInTheListsPlaceWithThePickedMarkerAboveThem() {
        let app = launch()
        let name = openFirstRow(app)
        XCTAssertTrue(atFold(name, app), "The map shows above the details: their name is at \(name.frame.minY) of \(screen(app).height)")

        // The map shows above them, with the picked pharmacy's marker in it.
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5), "The picked pharmacy has its marker")
        XCTAssertTrue(marker.isHittable, "The picked marker is in view")
        XCTAssertLessThan(marker.frame.maxY, name.frame.minY, "The picked marker stands above the sheet")
        XCTAssertGreaterThan(marker.frame.minY, 0)
        XCTAssertTrue(marker.label.hasPrefix(name.label), "It is the marker of the pharmacy the details name")

        // One sheet, with one grabber: nothing lies under the details but the map.
        XCTAssertEqual(app.buttons.matching(identifier: "sheet-grabber").count, 1, "One sheet, and no second one over it")
        XCTAssertFalse(app.buttons["lead-card"].exists, "The results are not in it while the details are")
        XCTAssertFalse(app.buttons["others-row"].exists)

        // What they are for is in view at this height, without pulling them up: one row of three equal buttons.
        let route = app.buttons["route"], call = app.buttons["call"], medicine = app.buttons["medicine"]
        XCTAssertTrue(route.isHittable, "The route button is in view")
        XCTAssertTrue(route.label.hasSuffix("Apple Kartoissa"), route.label)
        XCTAssertLessThan(route.frame.maxY, screen(app).height)
        XCTAssertTrue(medicine.isHittable, "Finland has a stock search of its own")
        for button in [call, medicine] where button.exists {
            XCTAssertEqual(button.frame.minY, route.frame.minY, accuracy: 1, "One row")
            XCTAssertEqual(button.frame.width, route.frame.width, accuracy: 1, "Equal buttons")
            XCTAssertEqual(button.frame.height, route.frame.height, accuracy: 1, "Equal buttons")
        }
        XCTAssertFalse(app.buttons["Näytä kartalla"].exists, "The web has no such button")
    }

    func testFromTheOpenListTheSheetComesDownWithTheDetailsAndGoesBackToTheListWhenTheyClose() {
        // The list, as after reading it: it covers the map.
        let app = launch(results: "large")
        let list = app.buttons["sheet-grabber"].firstMatch.frame.minY
        let name = openFirstRow(app)
        XCTAssertTrue(atFold(name, app), "The name is at \(name.frame.minY) of \(screen(app).height)")
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5))
        XCTAssertTrue(marker.isHittable, "The map shows above the sheet, although the list was open")
        XCTAssertLessThan(marker.frame.maxY, name.frame.minY)
        // Closed, the sheet shows what it showed before: the list, where it was left.
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        XCTAssertEqual(app.buttons["sheet-grabber"].firstMatch.frame.minY, list, accuracy: 2, "The list is there again")
        XCTAssertTrue(app.buttons.matching(identifier: "pharmacy-row").firstMatch.isHittable)
    }

    func testTheCardHasTheSameRowOfButtonsAsItsDetails() throws {
        let app = launch()
        let route = app.buttons["lead-route"]
        XCTAssertTrue(route.isHittable, "The nearest pharmacy is open at three in the afternoon")
        XCTAssertTrue(route.label.hasPrefix("Reitti kävellen: "), route.label)
        XCTAssertTrue(route.label.hasSuffix("Apple Kartoissa"), route.label)
        let labels = [route.label, app.buttons["call"].label, app.buttons["medicine"].label]
        XCTAssertTrue(app.buttons["call"].isHittable)
        XCTAssertTrue(app.buttons["medicine"].isHittable)
        XCTAssertEqual(app.buttons["call"].frame.width, route.frame.width, accuracy: 1)
        XCTAssertEqual(app.buttons["medicine"].frame.width, route.frame.width, accuracy: 1)
        app.buttons["lead-card"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).tap()
        XCTAssertTrue(app.staticTexts["pharmacy-name"].waitForExistence(timeout: 5))
        settle()
        XCTAssertEqual([app.buttons["route"].label, app.buttons["call"].label, app.buttons["medicine"].label], labels, "The same buttons in the card and in full")
    }

    func testUnderTheButtonsAreTheWebsRowsInTheWebsOrder() {
        let app = launch()
        app.buttons["lead-card"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        let parts = [app.buttons["route"], app.otherElements["facts"], app.buttons["next-open"], app.buttons["google-route"], app.staticTexts["footnote"]]
        for part in parts { XCTAssertTrue(part.exists, "\(part)") }
        let tops = parts.map(\.frame.minY)
        XCTAssertEqual(tops, tops.sorted(), "The buttons, the hours and the contacts, the next open one, the other map app, the footnote")
        XCTAssertTrue(app.buttons["next-open"].label.hasPrefix("Ei varastossa? Seuraava auki"), app.buttons["next-open"].label)
        XCTAssertTrue(app.buttons["google-route"].label.hasPrefix("Reitti Google Mapsissa"), app.buttons["google-route"].label)
        XCTAssertFalse(app.buttons["show-at-counter"].exists, "At home there is no card to show at the counter")

        // The next open one takes this one's place.
        let first = name.label
        app.buttons["next-open"].tap()
        settle()
        XCTAssertNotEqual(name.label, first)
        XCTAssertTrue(atFold(name, app), "With the map above it, as on the web: the name is at \(name.frame.minY)")
        XCTAssertTrue(app.buttons["marker-picked"].isHittable)
        XCTAssertEqual(app.buttons.matching(identifier: "sheet-grabber").count, 1)
        XCTAssertTrue(app.buttons["marker-picked"].label.hasPrefix(name.label))
    }

    func testAPullDownClosesThemAndThePharmacysCardIsWhatTheSheetHolds() {
        let app = launch()
        let name = openFirstRow(app)
        let picked = name.label
        drag(name, by: 520)
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "A pull down closes the details")
        // The sheet is at its lowest place, with the head of the picked pharmacy's card in it.
        XCTAssertTrue(app.buttons["lead-card"].isHittable)
        XCTAssertTrue(app.buttons["lead-card"].label.hasSuffix(picked), app.buttons["lead-card"].label)
        XCTAssertGreaterThan(app.buttons["sheet-grabber"].firstMatch.frame.minY, screen(app).height * 0.6, "It stays where the finger took it")
        // The pharmacy stays picked: its marker keeps its ring (`PickedPharmacyTouchTests`).
        XCTAssertTrue(app.buttons["marker-picked"].exists)
    }

    func testAFingerOnTheContentMovesTheSheetBeforeAnythingScrolls() {
        let app = launch()
        let name = openFirstRow(app)
        XCTAssertTrue(atFold(name, app))

        // Up: the sheet comes up whole. Had its content scrolled in place, the name would
        // have left by the sheet's upper edge and the marker would still show above it.
        // (By a little less than the sheet's whole way: what is left over of a longer pull scrolls the content.)
        drag(name, by: -330)
        XCTAssertLessThan(name.frame.minY, screen(app).height * 0.25, "The sheet is fully up")
        XCTAssertTrue(name.isHittable, "Its content is where it was in it: the name is the first line")
        XCTAssertFalse(app.buttons["marker-picked"].isHittable, "Fully up, the sheet covers the map")

        // Down again from the content's top: the map shows above them again, still open.
        drag(name, by: 300)
        XCTAssertTrue(name.exists, "A pull down from fully up goes to the place with the map above it first")
        XCTAssertTrue(atFold(name, app), "The name is at \(name.frame.minY) of \(screen(app).height)")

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

        XCTAssertNotEqual(name.label, first, "The details are the pharmacy's that was pressed")
        XCTAssertTrue(screen.markers.keys.contains { $0.hasPrefix(name.label) }, name.label)
        XCTAssertTrue(atFold(name, app), "The sheet stays with the map above it")
        XCTAssertTrue(app.buttons["marker-picked"].label.hasPrefix(name.label))
    }

    func testTheGrabberBringsThemDownToTheMapAndTheCloseButtonClosesThem() {
        // The second pharmacy of the results, with its details fully up from the start.
        let app = launch(["-select", "1", "-detail", "large"])
        // (`-select` waits a second after the results before it picks.)
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        settle()
        XCTAssertLessThan(name.frame.minY, screen(app).height * 0.25, "The details start fully up")

        let grabber = app.buttons["sheet-grabber"].firstMatch
        XCTAssertEqual(grabber.label, "Näytä vähemmän")
        grabber.tap()
        settle()
        XCTAssertTrue(atFold(name, app), "The name is at \(name.frame.minY) of \(screen(app).height)")
        XCTAssertEqual(grabber.label, "Näytä lisää")
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.isHittable)
        XCTAssertLessThan(marker.frame.maxY, name.frame.minY)

        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "The close button closes the details")
        settle()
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

    /// The results as the app itself frames them, which MapKit would frame anew whenever the sheet covers more or less of the map.
    func testFromTheFirstFramingThePharmacyOfTheCardOpensAndClosesWithTheMapStandingStill() throws {
        let app = launch()
        settle()
        let before = try MapScreen.read(app)
        let name = try pressLeadMarker(app)
        let opened = try MapScreen.read(app)
        let marker = try XCTUnwrap(before.markers.first { $0.key == opened.picked }?.value, "The nearest pharmacy's marker is in the first view")
        // Well above the details' edge, with room for the marker's name under it.
        if marker.midY < opened.sheetTop - 80 {
            assertSameMap(before, opened, "It shows above its details: the map stands still")
        } else {
            XCTAssertLessThan(try XCTUnwrap(opened.markers[opened.picked ?? ""]).midY, opened.sheetTop - 20, "It stands above its details")
        }
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        let closed = try MapScreen.read(app)
        assertSameMap(opened, closed, "Closed, the map stands still")
        XCTAssertEqual(closed.sheetTop, before.sheetTop, accuracy: 2, "And the sheet is where it was")
    }

    func testAMarkerInViewOpensAndClosesWithTheMapStandingStill() throws {
        let app = launch()
        try bringOut(app)
        let before = try MapScreen.read(app)
        // In view above where the pharmacy's details will be, under their hours and contacts at the most.
        let half = before.size.height * 0.42
        let marker = try XCTUnwrap(before.markersInView(top: 140).first { $0.frame.midY < half - 60 }, "No marker shows in the upper half")
        tap(CGPoint(x: marker.frame.midX, y: marker.frame.midY))
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        let opened = try MapScreen.read(app)
        assertSameMap(before, opened, "Opened, the map stands still")

        // A tap on bare map, off every marker, closes it as a pull down does.
        tap(try bareMap(opened))
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "A tap off the markers closes the details")
        settle()
        let closed = try MapScreen.read(app)
        assertSameMap(opened, closed, "Closed, the map stands still")
        XCTAssertNotNil(closed.picked, "The pharmacy stays picked")
        // The results are at their card again, not scrolled to a row of the list.
        XCTAssertTrue(app.buttons["lead-card"].isHittable, "The card leads the results")
        XCTAssertGreaterThan(app.buttons["lead-card"].frame.minY, closed.sheetTop)
        // And a tap off the markers with no details open does nothing.
        tap(try bareMap(closed))
        settle()
        assertSameMap(closed, try MapScreen.read(app), "Tapped with no details open, the map stands still")
    }

    func testAMarkerThatWouldBeUnderTheSheetMovesTheMapJustEnough() throws {
        let app = launch()
        try bringOut(app)
        let before = try MapScreen.read(app)
        let half = before.size.height * 0.47
        // One that shows above the results' sheet and would be under the pharmacy's: the lowest one
        // in view, brought down to the results' edge with a pan that begins on it.
        let edge = before.sheetTop - 45
        try XCTSkipUnless(edge > half + 10, "The results stand as high as a pharmacy's details")
        let lowest = try XCTUnwrap(before.markersInView(top: 140).last, "No marker shows above the sheet")
        let start = CGPoint(x: lowest.frame.midX, y: lowest.frame.midY)
        if start.y < edge - 5 {
            Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x, y: edge), over: 0.6)])
            settle()
        }
        let panned = try MapScreen.read(app)
        let marker = try XCTUnwrap(panned.markersInView(top: 140).last { $0.frame.midY > half }, "No marker shows between the two places' edges")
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
