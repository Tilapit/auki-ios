import CoreLocation
import XCTest

/// A picked pharmacy under a finger, in the Simulator: its route is on the map at once, it
/// stays picked when its details are swiped down, and one press goes back to the nearest. Run
/// on demand with the other touch tests (`README.md`, "Tests"): the app is the real one,
/// standing in Kamppi.
@MainActor
final class PickedPharmacyTouchTests: XCTestCase {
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

    /// What the map says of the route it draws: "Kävelyreitti: <the pharmacy>", or nothing.
    private var route: String {
        app.otherElements.matching(NSPredicate(format: "label == %@", "Kartta")).firstMatch.value as? String ?? ""
    }

    /// The name on the results' card: "Näytä tiedot: <name>".
    private var cardName: String {
        String(app.buttons["lead-card"].label.dropFirst("Näytä tiedot: ".count))
    }

    func testAPickedPharmacyKeepsItsRouteAndItsPlaceOnTheCardUntilOnePressGoesBackToTheNearest() throws {
        let nearest = cardName
        let routeAtFirst = route
        // Without Apple's walking times the list is by straight line and no route is drawn at all.
        let onFoot = !routeAtFirst.isEmpty
        if onFoot { XCTAssertEqual(routeAtFirst, "Kävelyreitti: \(nearest)", "With nothing picked the route goes to the nearest open one") }
        XCTAssertFalse(app.buttons["back-to-nearest"].exists)

        // The second pharmacy of the list, picked from its row.
        app.buttons["others-row"].tap()
        settle()
        app.buttons.matching(identifier: "pharmacy-row").element(boundBy: 1).tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        let picked = name.label
        XCTAssertNotEqual(picked, nearest)
        // Its route is on the map with its sheet: read as soon as the sheet can be.
        if onFoot { XCTAssertEqual(route, "Kävelyreitti: \(picked)", "The picked pharmacy's route is drawn at once") }
        settle()

        // Its details swiped down: the pharmacy stays picked, on the map and on the card.
        let start = name.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 520)))
        XCTAssertTrue(name.waitForNonExistence(timeout: 5), "A pull down closes the details")
        settle()
        // One place up from the lowest: the picked pharmacy's card.
        app.buttons["sheet-grabber"].firstMatch.tap()
        settle()
        let marker = app.buttons["marker-picked"]
        XCTAssertTrue(marker.exists, "Its marker keeps its ring")
        XCTAssertTrue(marker.label.hasPrefix(picked), marker.label)
        if onFoot { XCTAssertEqual(route, "Kävelyreitti: \(picked)", "Its route stays: the map does not go back to the nearest one") }
        XCTAssertEqual(cardName, picked, "The results' card is the picked pharmacy's")
        XCTAssertTrue(app.staticTexts["Valitsemasi apteekki"].exists)

        // The way back is one press, and says where it leads.
        let back = app.buttons["back-to-nearest"]
        XCTAssertTrue(back.isHittable, "One clear press goes back to the nearest")
        XCTAssertTrue(back.label.contains("Palaa lähimpään auki olevaan") || back.label.contains("Palaa ensimmäisenä avautuvaan"), back.label)
        XCTAssertTrue(back.label.contains(nearest), back.label)
        back.tap()
        settle()
        XCTAssertFalse(app.buttons["marker-picked"].exists, "Nothing is picked any more")
        XCTAssertFalse(back.exists)
        XCTAssertEqual(cardName, nearest, "The card is the nearest one's again")
        if onFoot { XCTAssertEqual(route, "Kävelyreitti: \(nearest)") }
        XCTAssertTrue(app.buttons["others-row"].isHittable)
    }

    func testAPressOnThePickedCardOpensItsDetailsAgainAndAnotherPickTakesItsPlace() throws {
        app.buttons["others-row"].tap()
        settle()
        app.buttons.matching(identifier: "pharmacy-row").element(boundBy: 1).tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        let picked = name.label
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        // Closed with its button, the list is there again, and the pharmacy stays picked too.
        app.buttons["sheet-grabber"].firstMatch.tap()
        settle()
        XCTAssertEqual(cardName, picked, "Closed with its button, the pharmacy stays picked too")

        // The card of the picked pharmacy opens it again, fully up.
        app.buttons["lead-card"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.2)).tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        XCTAssertEqual(name.label, picked)
        XCTAssertLessThan(name.frame.minY, app.windows.firstMatch.frame.height * 0.25)
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()

        // Another pharmacy picked from the list takes its place.
        app.buttons["others-row"].tap()
        settle()
        app.buttons.matching(identifier: "pharmacy-row").element(boundBy: 3).tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        let other = name.label
        XCTAssertNotEqual(other, picked)
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
        settle()
        app.buttons["sheet-grabber"].firstMatch.tap()
        settle()
        XCTAssertEqual(cardName, other)
        XCTAssertTrue(app.buttons["marker-picked"].label.hasPrefix(other))
    }
}
