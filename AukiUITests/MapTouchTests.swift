import CoreLocation
import XCTest

/// Fingers on the map, in the Simulator: a pan and a pinch work wherever the fingers land,
/// markers included, and a tap on a marker still picks its pharmacy. Run on demand with the
/// other touch tests (`README.md`, "Tests"): the app is the real one, standing in Kamppi.
///
/// A marker used to be a button, and a button keeps the touch that begins on it: a pinch with
/// one finger on a marker did not zoom the map, and pressed the marker instead.
@MainActor
final class MapTouchTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1689, longitude: 24.9316))
        app = XCUIApplication()
        app.launchArguments = ["-autostart", "-detent", "card", "-AppleLanguages", "(fi)", "-home", "FI"] + Afternoon.arguments
        app.launch()
        XCTAssertTrue(app.staticTexts["results-title"].waitForExistence(timeout: 30), "No results came. The app needs the location permission and the network.")
        // The map has framed the results, and the halo has come in.
        settle(3)
        // Brought out once from bare map, so that several markers show above the sheet.
        let screen = try MapScreen.read(app)
        let low = CGPoint(x: screen.size.width / 2, y: screen.sheetTop - 70)
        if screen.markersInView().count < 4 {
            Touch.perform(Touch.pinch(CGPoint(x: low.x - 80, y: low.y - 10), CGPoint(x: low.x + 80, y: low.y + 10), by: 0.5, over: 0.5))
            settle(1.5)
        }
    }

    private func settle(_ seconds: Double = 1.2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func middle(_ frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.midY)
    }

    func testAPinchWithOneFingerOnAMarkerZoomsTheMap() throws {
        // Together first: zoomed in, the map above the sheet may hold no marker to begin on.
        for apart in [false, true] {
            let before = try MapScreen.read(app)
            let marker = try XCTUnwrap(before.markersInView().first, "No marker shows above the sheet")
            // One finger in the middle of the marker's disc, the other 80 points away on the map.
            let on = middle(marker.frame)
            let other = CGPoint(x: on.x + (on.x < before.size.width / 2 ? 80 : -80), y: on.y + 12)
            Touch.perform(Touch.pinch(on, other, by: apart ? 1.7 : 1 / 1.7, over: 0.5))
            settle()
            let after = try MapScreen.read(app)
            let scaled = try XCTUnwrap(before.change(to: after).scaled, "Too few markers in view to tell a zoom by")
            if apart {
                XCTAssertGreaterThan(scaled, 1.25, "Fingers apart, one of them on a marker: the map zooms in")
            } else {
                XCTAssertLessThan(scaled, 0.8, "Fingers together, one of them on a marker: the map zooms out")
            }
            XCTAssertFalse(app.staticTexts["pharmacy-name"].exists, "A pinch is not a press: no pharmacy's sheet opens")
            XCTAssertNil(after.picked)
        }
    }

    func testAPinchWithBothFingersOnMarkersZoomsTheMap() throws {
        let before = try MapScreen.read(app)
        let markers = before.markersInView()
        let first = try XCTUnwrap(markers.first, "No marker shows above the sheet")
        // The marker farthest from the first, so the fingers have room to come together.
        let second = try XCTUnwrap(markers.dropFirst().max { hypot($0.frame.midX - first.frame.midX, $0.frame.midY - first.frame.midY) < hypot($1.frame.midX - first.frame.midX, $1.frame.midY - first.frame.midY) }, "Only one marker shows above the sheet")
        Touch.perform(Touch.pinch(middle(first.frame), middle(second.frame), by: 0.6, over: 0.5))
        settle()
        let after = try MapScreen.read(app)
        let scaled = try XCTUnwrap(before.change(to: after).scaled)
        XCTAssertLessThan(scaled, 0.85, "Both fingers on markers, brought together: the map zooms out")
        XCTAssertFalse(app.staticTexts["pharmacy-name"].exists)
    }

    func testAPanThatBeginsOnAMarkerMovesTheMap() throws {
        for (dx, dy) in [(70.0, 0.0), (-70.0, 0.0), (0.0, -60.0), (0.0, 60.0)] {
            let before = try MapScreen.read(app)
            let marker = try XCTUnwrap(before.markersInView().first, "No marker shows above the sheet")
            let start = middle(marker.frame)
            Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x + dx, y: start.y + dy), over: 0.35)])
            settle()
            let after = try MapScreen.read(app)
            XCTAssertGreaterThan(before.change(to: after).moved, 30, "A finger down on a marker and moved by \(Int(dx)), \(Int(dy)): the map moves with it")
            XCTAssertFalse(app.staticTexts["pharmacy-name"].exists, "A pan is not a press")
        }
    }

    func testAPanThatBeginsOnTheLocationDotMovesTheMap() throws {
        for (dx, dy) in [(70.0, 0.0), (-70.0, 0.0), (0.0, -60.0), (0.0, 60.0)] {
            let before = try MapScreen.read(app)
            let dot = try XCTUnwrap(before.dot, "The dot of the device's position is not on the map")
            try XCTSkipUnless(dot.midY > 120 && dot.midY < before.sheetTop - 20, "The dot is not in the part of the map above the sheet")
            let start = middle(dot)
            Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x + dx, y: start.y + dy), over: 0.35)])
            settle()
            let after = try MapScreen.read(app)
            XCTAssertGreaterThan(before.change(to: after).moved, 30, "A finger down on the location dot and moved by \(Int(dx)), \(Int(dy)): the map moves with it")
        }
    }

    func testATapOnAMarkersDiscPicksItAndATapBesideItPicksNothing() throws {
        let before = try MapScreen.read(app)
        // A marker with a side to it where 20 points from its middle is on no other marker's disc.
        var found: (marker: (label: String, frame: CGRect), beside: CGPoint)?
        for candidate in before.markersInView() where found == nil {
            for (dx, dy) in [(-20.0, 0.0), (20.0, 0.0), (0.0, -20.0), (0.0, 20.0)] {
                let beside = CGPoint(x: candidate.frame.midX + dx, y: candidate.frame.midY + dy)
                if !before.markers.contains(where: { $0.key != candidate.label && hypot($0.value.midX - beside.x, $0.value.midY - beside.y) < 18 }) {
                    found = (candidate, beside)
                    break
                }
            }
        }
        let (marker, beside) = try XCTUnwrap(found, "No marker above the sheet has a free side")
        let centre = middle(marker.frame)

        // 20 points from the middle: inside the 44 points the marker is laid out in, outside the 30 of its disc.
        Touch.perform([[(beside, 0), (beside, 0.08)]])
        settle()
        XCTAssertFalse(app.staticTexts["pharmacy-name"].exists, "A tap beside the disc picks nothing")

        // 8 points from the middle, on the side away from the first tap: on the disc.
        let on = CGPoint(x: centre.x - (beside.x - centre.x) * 0.4, y: centre.y - (beside.y - centre.y) * 0.4)
        Touch.perform([[(on, 0), (on, 0.08)]])
        let name = app.staticTexts["pharmacy-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "A tap on a marker's disc opens its pharmacy's sheet")
        settle()
        XCTAssertTrue(marker.label.hasPrefix(name.label), "It is the pharmacy of the marker that was tapped: \(marker.label) / \(name.label)")
        XCTAssertEqual(try MapScreen.read(app).picked, marker.label)
    }

    func testTheHaloTakesNoTapAndIsNoPartOfItsMarker() throws {
        let screen = try MapScreen.read(app)
        for (label, frame) in screen.markers {
            XCTAssertLessThanOrEqual(frame.width, 44.5, "\(label): a marker measures no more than its own 44 points, with or without the halo")
        }
        // The first marker of the results is the nearest open one, which has the halo: 30 points from its middle is in the halo.
        let lead = app.buttons["lead-route"]
        try XCTSkipUnless(lead.exists, "No pharmacy nearby is open right now: no marker has the halo")
        let name = lead.label
        let haloed = try XCTUnwrap(screen.markersInView(top: 60).first { marker in name.contains(marker.label.components(separatedBy: ",")[0]) }, "The nearest open pharmacy's marker is not in view")
        let beside = CGPoint(x: haloed.frame.midX, y: haloed.frame.midY - 30)
        try XCTSkipIf(screen.markers.contains { $0.key != haloed.label && hypot($0.value.midX - beside.x, $0.value.midY - beside.y) < 20 }, "Another marker stands in the halo")
        Touch.perform([[(beside, 0), (beside, 0.08)]])
        settle()
        XCTAssertFalse(app.staticTexts["pharmacy-name"].exists, "A tap in the halo picks nothing")
    }
}
