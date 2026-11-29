import CoreLocation
import XCTest

/// Not a test: the main flow at a pace a person can follow, for the README's video. Skipped
/// unless `scripts/record-tour.sh` runs it, which records the Simulator's screen meanwhile and
/// cuts the recording to the moments this prints (`TOUR-START`, `TOUR-END`, epoch seconds).
///
/// The app is the real one, standing in Kamppi at the real time of day, against the live data
/// host and Apple: the first window, the results, a pharmacy's sheet, and the search for a place.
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
        app.launchArguments = ["-AppleLanguages", "(fi)", "-detent", "medium", "-home", "FI"]
        app.launch()

        // The first window: one sentence, two ways.
        let locate = app.buttons["Näytä apteekit lähelläni"]
        XCTAssertTrue(locate.waitForExistence(timeout: 15))
        pause(0.5)
        mark("TOUR-START")
        pause(2)
        locate.tap()

        // The answer: the nearest open one, on foot, and the others in walking order.
        let title = app.staticTexts["results-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 30))
        pause(3.5)
        // The sheet up by its head: the whole list.
        let head = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        head.press(forDuration: 0.1, thenDragTo: head.withOffset(CGVector(dx: 0, dy: -380)))
        pause(2.5)

        // Its sheet: the status, the hours, the call and the route.
        app.buttons["lead-route"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["pharmacy-name"].waitForExistence(timeout: 5))
        pause(3.5)
        app.buttons["close"].tap()
        pause(1)

        // Somewhere else, by its name.
        app.buttons["search-elsewhere"].tap()
        let field = app.textFields["place-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        pause(0.6)
        field.typeText("Riika")
        pause(0.6)
        app.buttons["place-submit"].tap()
        XCTAssertTrue(app.staticTexts["results-place"].waitForExistence(timeout: 30))
        pause(4.5)
        mark("TOUR-END")
    }
}
