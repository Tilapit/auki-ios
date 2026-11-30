import CoreLocation
import XCTest

/// A pharmacy's details by its country, under a finger, in the Simulator: the medicine
/// hand-off in Finland, and in Germany the duty lookup of a pharmacy that is closed. Run on
/// demand with the other touch tests (`README.md`, "Tests"): the app is the real one, so it
/// needs the network. Nothing that leaves the app is pressed: not the service's link, not a call.
@MainActor
final class DetailsTouchTests: XCTestCase {
    private func launch(at place: CLLocation, _ more: [String]) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: place)
        let app = XCUIApplication()
        app.launchArguments = ["-autostart", "-AppleLanguages", "(fi)", "-home", "FI"] + more
        app.launch()
        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the location permission and the network.")
        Thread.sleep(forTimeInterval: 2.5)
        return app
    }

    /// Scrolls the pharmacy's sheet until the element can be pressed.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.waitForExistence(timeout: 5) else { return false }
        // The pharmacy's own sheet, not the results' under it.
        let sheet = app.scrollViews.containing(.staticText, identifier: "pharmacy-name").firstMatch
        for _ in 0..<6 where !element.isHittable {
            sheet.swipeUp(velocity: .slow)
        }
        return element.isHittable
    }

    func testTheMedicineHandOffAsksTheNameOnThePhoneAndSaysWhereItGoes() {
        // Kamppi: Finland's stock search takes a name.
        let app = launch(at: CLLocation(latitude: 60.1689, longitude: 24.9316), ["-select", "1", "-detail", "large"])
        XCTAssertTrue(app.staticTexts["pharmacy-name"].waitForExistence(timeout: 10))
        let pharmacy = app.staticTexts["pharmacy-name"].label
        let entry = app.buttons["medicine"]
        XCTAssertTrue(reveal(entry, in: app), "The details offer the country's own stock search")
        XCTAssertTrue(entry.label.contains("Tarkista lääkkeen saatavuus"), entry.label)
        XCTAssertTrue(entry.label.contains("apteekki.fi"), "It says where the check is made: \(entry.label)")
        entry.tap()

        XCTAssertTrue(app.staticTexts["medicine-title"].waitForExistence(timeout: 5))
        let field = app.textFields["medicine-field"]
        XCTAssertTrue(field.exists, "The service's address takes a name, so the field is offered")
        field.tap()
        field.typeText("Burana")
        XCTAssertEqual(field.value as? String, "Burana", "The name stands as typed: not corrected, not capitalised")

        // Where the name goes, said before the link is opened; the link itself is not pressed.
        let sent = app.staticTexts["medicine-sent"]
        XCTAssertTrue(sent.label.contains("suoraan sivustolle apteekki.fi"), sent.label)
        XCTAssertTrue(sent.label.contains("Sitä ei lähetetä tämän sovelluksen palvelimelle eikä tallenneta."), sent.label)
        let open = app.buttons["medicine-open"]
        XCTAssertTrue(open.exists)
        XCTAssertTrue(open.label.hasPrefix("Avaa apteekki.fi"), open.label)
        // The steps from the site's list to this pharmacy name the pharmacy.
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Etsi listasta \(pharmacy)")).firstMatch.exists, "The steps name \(pharmacy)")

        // The name does not outlive the sheet.
        app.buttons["medicine-close"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(reveal(entry, in: app))
        entry.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertNotEqual(field.value as? String, "Burana", "Opened again, the field is empty")
    }

    func testInGermanyAClosedPharmacysDetailsPointToTheDutyLookup() {
        // Berlin at four in the night, when a pharmacy with ordinary hours is closed: the clock is set to the coming night.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let night = calendar.nextDate(after: Date(), matching: DateComponents(hour: 4, minute: 0), matchingPolicy: .nextTime)!
        let app = launch(at: CLLocation(latitude: 52.5200, longitude: 13.4050), ["-now", String(Int(night.timeIntervalSince1970)), "-detent", "list"])
        // The first pharmacy of the list that is closed by its hours, whichever that is tonight.
        let closed = app.buttons.matching(identifier: "pharmacy-row").matching(NSPredicate(format: "label CONTAINS %@", "Kiinni")).firstMatch
        XCTAssertTrue(closed.waitForExistence(timeout: 5), "No pharmacy of the list is closed at four in the night")
        closed.tap()
        XCTAssertTrue(app.staticTexts["pharmacy-name"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.2)

        let lookup = app.buttons["duty-lookup"]
        XCTAssertTrue(reveal(lookup, in: app), "Where pharmacies take turns and this one is closed, the details point to the country's lookup")
        XCTAssertTrue(lookup.label.contains("Hae päivystävä apteekki"), lookup.label)
        XCTAssertTrue(lookup.label.contains("aponet.de"), lookup.label)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", "Saksa: apteekit päivystävät vuorotellen")).firstMatch.exists)
        let phone = app.buttons["duty-phone"]
        XCTAssertTrue(reveal(phone, in: app))
        XCTAssertTrue(phone.label.contains("Soita 0800 00 22 8 33"), phone.label)

        // Germany's stock service is another than Finland's, and says so on the way in.
        app.scrollViews.containing(.staticText, identifier: "pharmacy-name").firstMatch.swipeDown(velocity: .fast)
        let entry = app.buttons["medicine"]
        XCTAssertTrue(reveal(entry, in: app))
        XCTAssertTrue(entry.label.contains("ihreapotheken.de"), entry.label)
    }
}
