import CoreLocation
import XCTest

/// A drag down from the list, from every place it can begin: the sheet comes down with it, the
/// next drag works too, and nothing the finger began on is pressed. Run on demand with the other
/// touch tests (`README.md`, "Tests"): the app is the real one, standing in Kamppi.
@MainActor
final class SheetDragTouchTests: XCTestCase {
    private var app: XCUIApplication!
    /// Where the sheet stands at its card, and the screen.
    private var card: CGFloat = 0
    private var size: CGSize = .zero

    /// How long the finger rests before it drags: not at all, as in a flick, and as long as a button needs to take it for a press.
    private let rests = [0.05, 0.4]

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1689, longitude: 24.9316))
        app = XCUIApplication()
        app.launchArguments = ["-autostart", "-AppleLanguages", "(fi)", "-home", "FI"] + Afternoon.arguments
        app.launch()
        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the location permission and the network.")
        settle(2)
        card = try MapScreen.read(app).sheetTop
        size = app.windows.firstMatch.frame.size
    }

    private func settle(_ seconds: Double = 1.4) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func sheetTop() throws -> CGFloat { try MapScreen.read(app).sheetTop }

    private func drag(x: CGFloat, from: CGFloat, to: CGFloat, over seconds: Double = 0.7, rest: Double = 0.05) {
        Touch.perform([Touch.line(from: CGPoint(x: x, y: from), to: CGPoint(x: x, y: to), over: seconds, hold: rest)])
        settle()
    }

    /// Scrolls the list by 300 points and no further: the finger stands still before it lifts.
    private func scrollTheList() {
        var path = Touch.line(from: CGPoint(x: size.width / 2, y: 700), to: CGPoint(x: size.width / 2, y: 400), over: 0.5)
        for _ in 1...18 { path.append((path.last!.point, path.last!.at + 1.0 / 60)) }
        Touch.perform([path])
        settle()
        XCTAssertFalse(app.buttons["lead-card"].isHittable, "The list is scrolled")
    }

    /// Brings the sheet up to the list from wherever it stands. Gives where its edge is there.
    private func toTheList() throws -> CGFloat {
        let top = try sheetTop()
        if top > 100 { drag(x: size.width / 2, from: top + 11, to: 100) }
        let list = try sheetTop()
        XCTAssertLessThan(list, 100, "The sheet is fully up")
        return list
    }

    private func assertNothingOpened(_ what: String) {
        XCTAssertFalse(app.buttons["close"].exists, "\(what): a drag opens no pharmacy")
    }

    func testDownFromAnUnscrolledListFromEveryPlaceTheDragCanBegin() throws {
        let spots: [(name: String, x: CGFloat, y: CGFloat)] = [
            ("the grabber", size.width / 2, 11), ("beside the grabber", 60, 11), ("the card", size.width / 3, 90), ("a row", size.width / 3, 450),
        ]
        for spot in spots {
            for rest in rests {
                let what = "From \(spot.name), after a rest of \(rest) s"
                let list = try toTheList()
                // As far down as the sheet's edge goes from the list to the card.
                drag(x: spot.x, from: list + spot.y, to: min(list + spot.y + card - list, size.height - 20), rest: rest)
                assertNothingOpened(what)
                let top = try sheetTop()
                XCTAssertGreaterThan(top, list + 150, "\(what): the sheet comes down. It stands at \(top)")
                // And the next drag works too: up again, and down by the same place.
                let again = try toTheList()
                drag(x: spot.x, from: again + spot.y, to: min(again + spot.y + card - again, size.height - 20), rest: rest)
                assertNothingOpened("\(what), again")
                XCTAssertGreaterThan(try sheetTop(), again + 150, "\(what): and it comes down the next time")
            }
        }
    }

    func testDownFromAScrolledListByTheGrabberAndByTheListItself() throws {
        for rest in rests {
            // By the grabber's strip, on the grabber and beside it: at once, however far the list is scrolled.
            for x in [size.width / 2, 60] {
                let list = try toTheList()
                scrollTheList()
                drag(x: x, from: list + 11, to: card + 11, rest: rest)
                assertNothingOpened("By the grabber's strip at \(x)")
                XCTAssertGreaterThan(try sheetTop(), list + 150, "Scrolled, the sheet comes down by its grabber's strip at \(x) after a rest of \(rest) s")
                XCTAssertTrue(app.buttons["lead-card"].isHittable, "With its card in it")
            }
            // By the list: the first drag scrolls it back to its top, the next one brings the sheet down.
            let list = try toTheList()
            scrollTheList()
            drag(x: size.width / 3, from: 400, to: 760, rest: rest)
            assertNothingOpened("The drag that scrolls the list")
            if try sheetTop() < 100 {
                XCTAssertTrue(app.buttons["lead-card"].isHittable, "The list is at its top again")
                drag(x: size.width / 3, from: 350, to: min(350 + card - list, size.height - 20), rest: rest)
                assertNothingOpened("The drag after it")
            }
            XCTAssertGreaterThan(try sheetTop(), list + 150, "And then the sheet comes down by the list, after a rest of \(rest) s")
        }
    }

    func testAPressAfterADragIsAPress() throws {
        let list = try toTheList()
        drag(x: size.width / 3, from: list + 90, to: list + 90 + card - list, rest: 0.4)
        assertNothingOpened("The drag")
        app.buttons["lead-card"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).tap()
        XCTAssertTrue(app.staticTexts["pharmacy-name"].waitForExistence(timeout: 5), "A press on the card still opens its pharmacy")
    }

    func testAPharmacysDetailsAreDraggedByTheirButtonsAndNoneOfThemIsPressed() throws {
        // With the map above them, and dragged up by the medicine button, which would open a sheet.
        app.buttons["lead-card"].coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.25)).tap()
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        settle()
        app.buttons["sheet-grabber"].firstMatch.tap()
        settle()
        XCTAssertGreaterThan(name.frame.minY, size.height * 0.35, "The map shows above the details")
        for rest in rests {
            let button = app.buttons["medicine"].frame
            // (A little less than the sheet's whole way: what is left over of a longer pull scrolls the content.)
            drag(x: button.midX, from: button.midY, to: button.midY - 320, rest: rest)
            XCTAssertFalse(app.staticTexts["medicine-title"].exists, "Dragged by, not pressed")
            XCTAssertLessThan(name.frame.minY, size.height * 0.25, "The sheet comes fully up")
            let up = app.buttons["medicine"].frame
            drag(x: up.midX, from: up.midY, to: up.midY + 320, rest: rest)
            XCTAssertFalse(app.staticTexts["medicine-title"].exists, "Dragged by, not pressed")
            XCTAssertTrue(name.exists)
            XCTAssertGreaterThan(name.frame.minY, size.height * 0.35, "And down to where the map shows above it again")
        }
        app.buttons["close"].tap()
        XCTAssertTrue(name.waitForNonExistence(timeout: 5))
    }
}
