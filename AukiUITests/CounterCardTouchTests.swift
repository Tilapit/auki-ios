import CoreLocation
import XCTest

/// "Resepti kotimaasta?" and the counter card under a finger, in the Simulator. Run on demand
/// with the other touch tests (`README.md`, "Tests"): the app is the real one, standing in
/// Kamppi, so it needs the network. Nothing that leaves the app is pressed.
///
/// The device's region is the United States, a country the list does not have: the banner
/// shows "Muu maa" without asking, and a prescription from outside the EU, the EEA and
/// Switzerland has no card in Finland. Austria picked in the banner's one control brings the
/// card, which opens over the whole screen, keeps the screen on, and closes.
@MainActor
final class CounterCardTouchTests: XCTestCase {
    func testTheBannerTakesTheDevicesRegionAndOneControlChangesIt() {
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1689, longitude: 24.9316))
        let app = XCUIApplication()
        app.launchArguments = ["-autostart", "-detent", "large", "-home", "", "-AppleLanguages", "(fi)", "-AppleLocale", "en_US"]
        app.launch()

        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the network.")
        let control = app.buttons["banner-home"]
        XCTAssertTrue(reveal(control, in: app), "The banner is there without a question")
        XCTAssertEqual(control.value as? String, "Muu maa")
        XCTAssertFalse(app.buttons["show-at-counter"].exists, "Outside the EU, the EEA and Switzerland, Finland takes no prescription: no card to show")

        control.tap()
        let austria = app.buttons["Itävalta"]
        XCTAssertTrue(austria.waitForExistence(timeout: 5))
        austria.tap()
        // The control changes a moment after the press.
        expectation(for: NSPredicate(format: "value == %@", "Itävalta"), evaluatedWith: control)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.staticTexts["Itävallassa kirjoitettu paperinen resepti kelpaa Suomessa, kun siinä on vaaditut tiedot."].waitForExistence(timeout: 5))

        let open = app.buttons["show-at-counter"]
        XCTAssertTrue(reveal(open, in: app), "With an Austrian prescription the card is offered")
        open.tap()
        let local = app.descendants(matching: .any)["counter-local"].firstMatch
        XCTAssertTrue(local.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["counter-english"].exists, "English under the pharmacy's language")
        XCTAssertTrue(app.staticTexts["counter-awake"].waitForExistence(timeout: 2), "The screen is kept on while the card is open")
        XCTAssertFalse(app.descendants(matching: .any)["counter-unreviewed"].exists, "The Finnish lines are reviewed: no badge")
        XCTAssertFalse(app.staticTexts["results-title"].isHittable, "The card covers the whole screen")

        app.buttons["counter-close"].tap()
        XCTAssertTrue(local.waitForNonExistence(timeout: 5))

        // The pick is kept on the device: the next launch starts from it.
        app.terminate()
        app.launchArguments = ["-autostart", "-detent", "large", "-AppleLanguages", "(fi)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30))
        XCTAssertTrue(reveal(app.buttons["banner-home"], in: app))
        XCTAssertEqual(app.buttons["banner-home"].value as? String, "Itävalta")
    }

    /// Scrolls the results' sheet until the element can be pressed.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.waitForExistence(timeout: 10) else { return false }
        for _ in 0..<6 where !element.isHittable {
            app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        }
        return element.isHittable
    }
}
