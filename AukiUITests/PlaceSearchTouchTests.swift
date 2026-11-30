import XCTest

/// The place search under a finger, in the Simulator: from the first window to the results of
/// a typed place, and back. Run on demand with the touch tests of the sheet (`README.md`,
/// "Tests"): the app is the real one, so it needs the network. It asks Apple's search for one
/// name, "Kamppi", and nothing that leaves the app is pressed.
@MainActor
final class PlaceSearchTouchTests: XCTestCase {
    func testAPlaceTypedAndSubmittedLeadsToItsResultsAndBack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        // A prescription from Finland, at home in Kamppi: no prescription banner in the results.
        app.launchArguments = ["-detent", "card", "-AppleLanguages", "(fi)", "-home", "FI"]
        app.launch()

        // The first window's second way: the place search, with the field ready for typing.
        let open = app.buttons["open-place-search"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        let field = app.textFields["place-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "Opened by choice, the keyboard is up")

        // Nothing is looked up while typing: the search runs when the name is submitted.
        field.typeText("Kamppi")
        XCTAssertFalse(app.staticTexts["results-title"].exists)
        app.buttons["place-submit"].tap()

        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the network.")
        // The bar over the map names the place, and is the way to another one.
        let place = app.buttons["search-elsewhere"]
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        XCTAssertTrue((place.value as? String ?? "").hasPrefix("Kamppi"), "The results say which place they are from: \(String(describing: place.value))")
        XCTAssertGreaterThan(app.buttons.matching(identifier: "pharmacy-row").count, 0)

        // From the results, the search opens again, and "Takaisin" returns to the same results.
        place.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.buttons["Takaisin"].tap()
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        XCTAssertTrue((place.value as? String ?? "").hasPrefix("Kamppi"))
    }

    /// After a search that didn't answer in time: the note says so, the name is still in the
    /// field, and "Yritä uudelleen" searches the same name again. (`-lookup timeout` puts the
    /// note there without waiting the fifteen seconds; the press asks Apple's search for "Kamppi".)
    func testAfterASearchThatDidNotAnswerOnePressTriesTheSameNameAgain() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-place", "Kamppi", "-lookup", "timeout", "-AppleLanguages", "(fi)", "-home", "FI"]
        app.launch()

        let note = app.descendants(matching: .any)["lookup-note"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 10))
        XCTAssertTrue(note.label.hasPrefix("Haku ei vastannut ajoissa"), note.label)
        XCTAssertEqual(app.textFields["place-field"].value as? String, "Kamppi", "The name is still in the field")

        let retry = app.buttons["lookup-retry"]
        XCTAssertTrue(retry.isHittable)
        XCTAssertEqual(retry.label, "Yritä uudelleen")
        retry.tap()
        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the network.")
        XCTAssertTrue((app.buttons["search-elsewhere"].value as? String ?? "").hasPrefix("Kamppi"))
    }
}
