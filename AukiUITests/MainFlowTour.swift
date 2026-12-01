import CoreLocation
import XCTest

/// Not a test: the main flow at a pace a person can follow, for the README's video. Skipped
/// unless `scripts/record-tour.sh` runs it, which records the Simulator's screen meanwhile and
/// cuts the recording to the moments this prints (`TOUR-START`, `TOUR-END`, epoch seconds).
///
/// The app is the real one, standing in Kamppi at the real time of day, against the live data
/// host and Apple: the first window, the results, a pharmacy in full, and the search for a place.
@MainActor
final class MainFlowTour: XCTestCase {
    private func pause(_ seconds: Double) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func mark(_ name: String) {
        print("\(name) \(Date().timeIntervalSince1970)")
    }

    func testTheMainFlowAtAReadingPace() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["AUKI_TOUR"] == "1", "Only for recording the README's video: scripts/record-tour.sh")
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1689, longitude: 24.9316))
        let app = XCUIApplication()
        // A prescription from Finland: at home in Kamppi, abroad in Riga, whatever the simulator's region.
        app.launchArguments = ["-AppleLanguages", "(fi)", "-detent", "card", "-home", "FI"]
        app.launch()

        // The first window: one sentence, two ways.
        let locate = app.buttons["Näytä apteekit lähelläni"]
        XCTAssertTrue(locate.waitForExistence(timeout: 15))
        pause(0.5)
        mark("TOUR-START")
        pause(2)
        locate.tap()

        // The answer: the nearest open one, on foot, with its row of buttons, and the others as one row.
        let title = app.staticTexts["results-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 30))
        pause(3.5)
        // "Muut lähellä": the whole list.
        app.buttons["others-row"].tap()
        pause(2.5)
        app.buttons["sheet-grabber"].firstMatch.tap()
        pause(1)

        // A press on the card opens it in full where it is: the hours, the contacts, the next open one, the other map app.
        app.buttons["lead-card"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4)).tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        pause(3.5)
        // The next open one takes its place, with the map and its route above it.
        app.buttons["next-open"].tap()
        pause(3.2)
        app.buttons["close"].tap()
        pause(1.2)

        // Somewhere else, by its name.
        app.buttons["search-elsewhere"].tap()
        let field = app.textFields["place-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        pause(0.6)
        field.typeText("Riika")
        pause(0.6)
        app.buttons["place-submit"].tap()
        XCTAssertTrue(app.buttons["lead-card"].waitForExistence(timeout: 30))
        pause(3.5)
        // Abroad: what the country's pages say of a prescription from Finland, a pull up away.
        app.buttons["sheet-grabber"].firstMatch.tap()
        pause(1.4)
        app.buttons["sheet-grabber"].firstMatch.tap()
        pause(3.2)
        mark("TOUR-END")
        // The recorder's clock may run a little ahead: what it cuts at the end is still the app.
        pause(6)
    }
}
