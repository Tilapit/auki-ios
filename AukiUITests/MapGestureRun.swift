import XCTest

/// Not a test of every run: fingers on the map and the sheet, for measuring on a real iPhone
/// (`scripts/trace-gestures.sh`, which records the app with `xcrun xctrace` meanwhile).
/// Skipped unless that script runs it (`TEST_RUNNER_AUKI_GESTURES`).
///
/// It works on a release build too: it presses the first window's button itself and needs no
/// launch argument. The phone stands where it is, with the real data.
///
/// - `testEveryTouchMovesTheMap`: a pan from every point of a grid over the map above the sheet,
///   and pinches with the fingers on bare map and on markers. After each, the markers are read:
///   moved or not. A touch that does nothing fails it, with the point and what lay under it.
/// - `testGesturesForATrace`: pans, pinches and sheet drags at a steady pace, with nothing read
///   from the app in between (reading its elements costs the app frames of its own). It prints
///   when each gesture began, for finding it in the trace.
@MainActor
final class MapGestureRun: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["AUKI_GESTURES"] != nil, "Only for measuring on a device: scripts/trace-gestures.sh")
        continueAfterFailure = true
        app = XCUIApplication()
        // Debug builds: launch arguments for looking at a state (README.md, "Screenshots").
        app.launchArguments = (ProcessInfo.processInfo.environment["AUKI_ARGS"] ?? "").split(separator: " ").map(String.init)
        app.launch()
        let locate = app.buttons.matching(NSPredicate(format: "label IN %@", ["Näytä apteekit lähelläni", "Show pharmacies near me"])).firstMatch
        if locate.waitForExistence(timeout: 10) {
            locate.tap()
            allowLocationIfAsked()
        }
        XCTAssertTrue(app.buttons["lead-card"].waitForExistence(timeout: 40) || app.buttons["others-row"].exists, "No results came: the app needs the location and the network.")
        // The map's first frame, the halo and the walking route have come and settled.
        pause(4)
    }

    /// The system's location question, when the phone still asks it: "while using the app".
    private func allowLocationIfAsked() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: 3) else { return }
        let wanted = alert.buttons.matching(NSPredicate(format: "label IN %@", ["Salli appia käytettäessä", "Allow While Using App", "Salli apin käytön aikana"])).firstMatch
        if wanted.exists { wanted.tap() } else if alert.buttons.count > 1 { alert.buttons.element(boundBy: 1).tap() }
    }

    private func pause(_ seconds: Double) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// The screen as it is, kept with the test's results.
    private func attach(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private typealias Screen = MapScreen

    private func read() throws -> Screen { try MapScreen.read(app) }

    private func change(from before: Screen, to after: Screen) -> (moved: CGFloat, scaled: CGFloat?) { before.change(to: after) }

    private func under(_ point: CGPoint, in screen: Screen) -> String {
        if screen.controls.contains(where: { $0.contains(point) }) { return "the map's own button" }
        if let marker = screen.markers.first(where: { $0.value.contains(point) }) {
            let centre = CGPoint(x: marker.value.midX, y: marker.value.midY)
            return hypot(point.x - centre.x, point.y - centre.y) <= 15 ? "a marker's disc" : "a marker's 44 pt, beside its disc"
        }
        if screen.markers.contains(where: { $0.value.insetBy(dx: -22, dy: -22).contains(point) }) { return "within 22 pt of a marker" }
        if screen.sheetTop - point.y < 30 { return "within 30 pt of the sheet" }
        return "bare map"
    }

    // MARK: Every touch moves the map

    func testEveryTouchMovesTheMap() throws {
        var screen = try read()
        XCTAssertGreaterThan(screen.markers.count, 1, "The markers can be read")
        let top: CGFloat = 110
        let bottom = min(screen.sheetTop, screen.size.height) - 12
        print("PROBE screen \(Int(screen.size.width))x\(Int(screen.size.height)) sheet top \(Int(screen.sheetTop)) markers \(screen.markers.count)")

        // Pans: a finger down at each point of the grid, 60 pt along, up: right, left, up and down in
        // turn, so the map stays where it is.
        var pans = 0, deadPans: [String] = []
        let ways = [CGPoint(x: 60, y: 0), CGPoint(x: -60, y: 0), CGPoint(x: 0, y: -50), CGPoint(x: 0, y: 50)]
        var points: [CGPoint] = []
        for y in stride(from: top, through: bottom, by: 36) {
            for x in stride(from: CGFloat(40), through: screen.size.width - 40, by: 62) { points.append(CGPoint(x: x, y: y)) }
        }
        // And a row just above the sheet's edge, 12 points over its grabber.
        if let grabber = screen.grabber {
            for x in stride(from: CGFloat(40), through: screen.size.width - 40, by: 62) { points.append(CGPoint(x: x, y: grabber.minY - 12)) }
        }
        for (index, point) in points.enumerated() {
            let before = try read()
            // Every fifth pan begins on a marker, where a finger most often lands on a crowded map.
            var start = point
            if index % 5 == 4, let marker = before.markersInView(top: top).first { start = CGPoint(x: marker.frame.midX, y: marker.frame.midY) }
            guard start.y < (before.grabber?.minY ?? before.sheetTop) - 6 else { continue }
            let what = under(start, in: before)
            // A finger on the map's own button presses the button: not a pan.
            guard what != "the map's own button" else { continue }
            let way = ways[index % ways.count]
            Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x + way.x, y: start.y + way.y), over: 0.35)])
            pause(0.7)
            let after = try read()
            let moved = change(from: before, to: after).moved
            pans += 1
            let line = "PROBE pan at \(Int(start.x)),\(Int(start.y)) by \(Int(way.x)),\(Int(way.y)) on \(what): moved \(Int(moved)) pt"
            print(line)
            if moved < 20 { deadPans.append(line) }
            // A marker pressed by mistake opens its sheet: close it, so the next touch meets the same screen.
            if app.buttons["close"].exists { app.buttons["close"].tap(); pause(0.8) }
        }

        // Pinches: two fingers apart and together again. First the map is brought out, so that
        // enough markers are in view to tell a zoom by; then over a grid of bare map, with one
        // finger on a marker, and with both on markers.
        screen = try read()
        let safe = CGPoint(x: screen.size.width / 2, y: bottom - 60)
        for _ in 0..<2 where (try read()).markers.values.filter({ $0.midY > top && $0.midY < bottom }).count < 6 {
            Touch.perform(Touch.pinch(CGPoint(x: safe.x - 70, y: safe.y - 20), CGPoint(x: safe.x + 70, y: safe.y + 20), by: 0.55, over: 0.5))
            pause(1)
        }
        screen = try read()
        attach("before the pinches")
        print("PROBE tree\n" + app.debugDescription)
        var pinches = 0, untold = 0, deadPinches: [String] = [], opened: [String] = []
        var cases: [(String, CGPoint, CGPoint)] = []
        for y in stride(from: top + 40, through: bottom - 50, by: 60) {
            for x in [CGFloat(100), screen.size.width / 2, screen.size.width - 100] {
                cases.append(("level at \(Int(x)),\(Int(y))", CGPoint(x: x - 32, y: y), CGPoint(x: x + 32, y: y)))
            }
        }
        let inView = screen.markers.values.filter { $0.midY > top + 20 && $0.midY < bottom - 20 && $0.midX > 60 && $0.midX < screen.size.width - 60 }.sorted { $0.minY < $1.minY }
        for frame in inView.prefix(5) {
            let centre = CGPoint(x: frame.midX, y: frame.midY)
            cases.append(("one finger on a marker", centre, CGPoint(x: centre.x + (centre.x < screen.size.width / 2 ? 70 : -70), y: centre.y + 10)))
        }
        if inView.count > 1 {
            cases.append(("both fingers on markers", CGPoint(x: inView[0].midX, y: inView[0].midY), CGPoint(x: inView[1].midX, y: inView[1].midY)))
        }
        for (name, first, second) in cases {
            for apart in [true, false] {
                let before = try read()
                // The marker cases follow their markers, which the pinches before them have moved.
                var first = first, second = second
                if name.contains("marker") {
                    let now = before.markers.values.filter { $0.midY > top && $0.midY < bottom - 20 && $0.midX > 50 && $0.midX < before.size.width - 50 }
                    guard let frame = now.min(by: { hypot($0.midX - first.x, $0.midY - first.y) < hypot($1.midX - first.x, $1.midY - first.y) }) else { continue }
                    let moved = CGPoint(x: frame.midX - first.x, y: frame.midY - first.y)
                    first = CGPoint(x: frame.midX, y: frame.midY)
                    second = CGPoint(x: second.x + moved.x, y: min(second.y + moved.y, bottom - 10))
                    if name.contains("both"), let other = now.filter({ $0 != frame }).min(by: { hypot($0.midX - first.x, $0.midY - first.y) < hypot($1.midX - first.x, $1.midY - first.y) }) {
                        second = CGPoint(x: other.midX, y: other.midY)
                    }
                }
                let what = "\(under(first, in: before)) + \(under(second, in: before))"
                Touch.perform(Touch.pinch(first, second, by: apart ? 1.7 : 1 / 1.7, over: 0.5))
                pause(0.9)
                let after = try read()
                let scaled = change(from: before, to: after).scaled
                let sheet = app.buttons["close"].exists
                pinches += 1
                let line = "PROBE pinch \(apart ? "apart" : "together") \(name) (\(what)): \(scaled.map { "the markers' distances × " + String(format: "%.2f", $0) } ?? "too few markers in view to tell")\(sheet ? ", and a pharmacy's sheet opened" : "")"
                print(line)
                if let scaled {
                    if abs(scaled - 1) < 0.08 {
                        deadPinches.append(line)
                        attach("dead: \(name)")
                    }
                } else {
                    untold += 1
                }
                if sheet {
                    opened.append(line)
                    app.buttons["close"].tap()
                    pause(0.8)
                }
            }
        }

        // A press beside a marker: 30 pt from the middle of the one with the halo, which is in its
        // halo and outside its 44 points, and the same beside one without a halo. Neither is on a marker.
        var strayPresses: [String] = []
        screen = try read()
        for (label, frame) in screen.markers.sorted(by: { $0.value.width > $1.value.width }).prefix(3) where frame.midY > top + 40 && frame.midY < bottom - 40 {
            let beside = CGPoint(x: frame.midX - 30, y: frame.midY)
            guard !screen.markers.contains(where: { $0.key != label && $0.value.insetBy(dx: -8, dy: -8).contains(beside) }) else { continue }
            Touch.perform([[(beside, 0), (beside, 0.08)]])
            pause(1)
            let sheet = app.buttons["close"].exists
            let line = "PROBE press 30 pt beside the middle of a marker that measures \(Int(frame.width)) pt: \(sheet ? "its sheet opened" : "nothing opened")"
            print(line)
            if sheet {
                strayPresses.append(line)
                app.buttons["close"].tap()
                pause(0.8)
            }
        }

        print("PROBE result: \(pans - deadPans.count) of \(pans) pans moved the map; \(pinches - untold - deadPinches.count) of \(pinches - untold) pinches zoomed it (\(untold) could not be told); \(opened.count) pinches opened a pharmacy's sheet; \(strayPresses.count) presses beside a marker opened one")
        XCTAssertTrue(deadPans.isEmpty, "Pans that did nothing:\n" + deadPans.joined(separator: "\n"))
        XCTAssertTrue(deadPinches.isEmpty, "Pinches that did nothing:\n" + deadPinches.joined(separator: "\n"))
        XCTAssertTrue(opened.isEmpty, "Pinches that opened a pharmacy's sheet:\n" + opened.joined(separator: "\n"))
        XCTAssertTrue(strayPresses.isEmpty, "Presses beside a marker that opened its sheet:\n" + strayPresses.joined(separator: "\n"))
    }

    // MARK: Gestures at a steady pace, for a trace and for XCTest's own hitch metric

    /// A place to put a finger with no marker under it, nearest the middle of the map above the sheet, and the sheet's grabber.
    private func places() throws -> (start: CGPoint, grabber: CGPoint, height: CGFloat) {
        let screen = try read()
        let top: CGFloat = 110
        let bottom = min(screen.sheetTop, screen.size.height) - 12
        var candidates: [CGPoint] = []
        for y in stride(from: top + 30, through: bottom - 40, by: 24) {
            for x in stride(from: CGFloat(80), through: screen.size.width - 80, by: 24) { candidates.append(CGPoint(x: x, y: y)) }
        }
        let middle = CGPoint(x: screen.size.width / 2, y: (top + bottom) / 2)
        let free = candidates.filter { point in !screen.markers.values.contains { $0.insetBy(dx: -30, dy: -30).contains(point) } }
        let start = free.min { hypot($0.x - middle.x, $0.y - middle.y) < hypot($1.x - middle.x, $1.y - middle.y) } ?? middle
        return (start, CGPoint(x: screen.size.width / 2, y: screen.sheetTop + 11), screen.size.height)
    }

    private func mark(_ name: String) { print("GESTURE \(name) \(Date().timeIntervalSince1970)") }

    /// Pans: across, back, down, up, each with the finger moving all the way, then let go.
    private func pans(from start: CGPoint, rounds: Int = 3) {
        for round in 0..<rounds {
            for offset in [CGPoint(x: -120, y: 0), CGPoint(x: 120, y: 0), CGPoint(x: 0, y: 90), CGPoint(x: 0, y: -90)] {
                mark("pan \(round)")
                Touch.perform([Touch.line(from: start, to: CGPoint(x: start.x + offset.x, y: start.y + offset.y), over: 0.8)])
                pause(0.9)
            }
        }
    }

    /// Pinches: apart and together.
    private func pinches(around start: CGPoint, rounds: Int = 5) {
        for round in 0..<rounds {
            let a = CGPoint(x: start.x - 35, y: start.y - 10), b = CGPoint(x: start.x + 35, y: start.y + 10)
            mark("pinch apart \(round)")
            Touch.perform(Touch.pinch(a, b, by: 2.2, over: 0.9))
            pause(0.9)
            mark("pinch together \(round)")
            Touch.perform(Touch.pinch(a, b, by: 0.45, over: 0.9))
            pause(0.9)
        }
    }

    /// The sheet by its grabber: fully up, down to its lowest place, and back to where it was.
    private func sheetDrags(by grabber: CGPoint, height: CGFloat, rounds: Int = 3) {
        for round in 0..<rounds {
            mark("sheet up \(round)")
            Touch.perform([Touch.line(from: grabber, to: CGPoint(x: grabber.x, y: 120), over: 0.7)])
            pause(1.2)
            mark("sheet down \(round)")
            Touch.perform([Touch.line(from: CGPoint(x: grabber.x, y: 80), to: CGPoint(x: grabber.x, y: height - 100), over: 0.7)])
            pause(1.2)
            mark("sheet back \(round)")
            Touch.perform([Touch.line(from: CGPoint(x: grabber.x, y: height - 150), to: grabber, over: 0.7)])
            pause(1.2)
        }
    }

    func testGesturesForATrace() throws {
        let (start, grabber, height) = try places()
        print("GESTURES start \(Int(start.x)),\(Int(start.y)) grabber \(Int(grabber.y))")

        // The recorder attaches to the app while it stands still.
        print("GESTURES-READY \(Date().timeIntervalSince1970)")
        pause(Double(ProcessInfo.processInfo.environment["AUKI_GESTURES_WAIT"] ?? "") ?? 25)
        pans(from: start)
        pinches(around: start)
        sheetDrags(by: grabber, height: height)
        print("GESTURES-END \(Date().timeIntervalSince1970)")
        pause(2)
    }

    // The same gestures under XCTest's own hitch metric, with no recorder attached: one kind a test,
    // since a test measures once. The log has the number of hitches, their total and the ratio.

    private var once: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 1
        return options
    }

    func testHitchesOfPans() throws {
        let start = try places().start
        guard #available(iOS 26, *) else { throw XCTSkip("XCTHitchMetric needs iOS 26") }
        measure(metrics: [XCTHitchMetric(application: app)], options: once) { pans(from: start) }
    }

    func testHitchesOfPinches() throws {
        let start = try places().start
        guard #available(iOS 26, *) else { throw XCTSkip("XCTHitchMetric needs iOS 26") }
        measure(metrics: [XCTHitchMetric(application: app)], options: once) { pinches(around: start) }
    }

    func testHitchesOfSheetDrags() throws {
        let (_, grabber, height) = try places()
        guard #available(iOS 26, *) else { throw XCTSkip("XCTHitchMetric needs iOS 26") }
        measure(metrics: [XCTHitchMetric(application: app)], options: once) { sheetDrags(by: grabber, height: height) }
    }

    /// A pharmacy opened and closed, by its marker and by its close button, with the map above it.
    func testHitchesOfOpeningAPharmacy() throws {
        let screen = try read()
        let marker = try XCTUnwrap(screen.markersInView(top: 140).first, "No marker shows above the sheet")
        let onMarker = CGPoint(x: marker.frame.midX, y: marker.frame.midY)
        // The close button's place, read once, so that reading it costs the app no frames in the measuring.
        Touch.perform([[(onMarker, 0), (onMarker, 0.08)]])
        pause(2)
        XCTAssertTrue(app.buttons["close"].exists, "The marker opens its pharmacy")
        let close = app.buttons["close"].frame
        let onClose = CGPoint(x: close.midX, y: close.midY)
        Touch.perform([[(onClose, 0), (onClose, 0.08)]])
        pause(2)
        let moved = (try read()).markers[marker.label] ?? marker.frame
        let again = CGPoint(x: moved.midX, y: moved.midY)
        guard #available(iOS 26, *) else { throw XCTSkip("XCTHitchMetric needs iOS 26") }
        let options = XCTMeasureOptions()
        options.iterationCount = 1
        measure(metrics: [XCTHitchMetric(application: app), XCTCPUMetric(application: app)], options: options) {
            for _ in 0..<6 {
                Touch.perform([[(again, 0), (again, 0.08)]])
                pause(1.4)
                Touch.perform([[(onClose, 0), (onClose, 0.08)]])
                pause(1.4)
            }
        }
    }
}
