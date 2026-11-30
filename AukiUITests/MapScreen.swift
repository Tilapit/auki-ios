import XCTest

/// What the touch tests read off the map in one reading: where the markers are, and where the
/// sheet over the map begins. A pan or a pinch is told by the markers: they moved, or the
/// distances between them changed.
struct MapScreen {
    /// The markers by their label: a pharmacy's name, its status and its distance.
    var markers: [String: CGRect] = [:]
    /// The label of the picked one, when one is.
    var picked: String?
    /// The upper edge of the sheet on top: where its grabber begins.
    var sheetTop: CGFloat = .infinity
    /// The grabber of the sheet on top.
    var grabber: CGRect?
    /// The map's own buttons: the one that follows the location, and the compass when the map is turned.
    var controls: [CGRect] = []
    /// The dot of the device's position, as the system draws it.
    var dot: CGRect?
    var size: CGSize = .zero

    @MainActor
    static func read(_ app: XCUIApplication) throws -> MapScreen {
        var screen = MapScreen()
        let root = try app.snapshot()
        screen.size = root.frame.size
        var stack: [XCUIElementSnapshot] = [root]
        while let element = stack.popLast() {
            if element.identifier == "marker" || element.identifier == "marker-picked" {
                screen.markers[element.label] = element.frame
                if element.identifier == "marker-picked" { screen.picked = element.label }
            } else if element.elementType == .button, element.identifier.isEmpty, ["Tracking", "Seuranta", "Compass", "Kompassi"].contains(where: element.label.hasPrefix) {
                screen.controls.append(element.frame)
            } else if element.label == "My Location" || element.label == "Oma sijainti" {
                screen.dot = element.frame
            } else if element.identifier == "sheet-grabber" {
                // The grabber of the sheet on top is the one a finger meets: the highest one.
                if element.frame.minY < (screen.grabber?.minY ?? .infinity) { screen.grabber = element.frame }
                screen.sheetTop = min(screen.sheetTop, element.frame.minY)
            }
            stack.append(contentsOf: element.children)
        }
        return screen
    }

    /// The markers in the part of the map that shows above the sheet, highest first, with room to press them.
    func markersInView(top: CGFloat = 110) -> [(label: String, frame: CGRect)] {
        markers
            .filter { $0.value.midY > top + 20 && $0.value.midY < sheetTop - 30 && $0.value.midX > 60 && $0.value.midX < size.width - 60 }
            .map { (label: $0.key, frame: $0.value) }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    /// How far the markers of both readings have moved, and how much the distances between them
    /// changed: the median over every pair. Nil when fewer than two markers are in both readings.
    func change(to after: MapScreen) -> (moved: CGFloat, scaled: CGFloat?) {
        let common = markers.keys.filter { after.markers[$0] != nil }.sorted()
        var moved: CGFloat = 0
        for label in common {
            let a = markers[label]!, b = after.markers[label]!
            moved = max(moved, hypot(b.midX - a.midX, b.midY - a.midY))
        }
        var ratios: [CGFloat] = []
        for (i, first) in common.enumerated() {
            for second in common[(i + 1)...] {
                let was = hypot(markers[first]!.midX - markers[second]!.midX, markers[first]!.midY - markers[second]!.midY)
                let now = hypot(after.markers[first]!.midX - after.markers[second]!.midX, after.markers[first]!.midY - after.markers[second]!.midY)
                if was > 20 { ratios.append(now / was) }
            }
        }
        ratios.sort()
        return (moved, ratios.isEmpty ? nil : ratios[ratios.count / 2])
    }
}

/// The coming weekday afternoon at three in Helsinki, for the app's clock (`-now`): what is open in
/// Kamppi, and so what the card holds and how tall it is, is then the same whatever the hour of
/// the run. By night nothing nearby is open and the card is another one. The tiles hold eight
/// days of hours.
enum Afternoon {
    static var arguments: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Helsinki")!
        var moment = Date()
        repeat {
            moment = calendar.nextDate(after: moment, matching: DateComponents(hour: 15, minute: 0), matchingPolicy: .nextTime)!
        } while calendar.isDateInWeekend(moment)
        return ["-now", String(Int(moment.timeIntervalSince1970))]
    }
}

/// Fingers at given points of the screen, one or several at once. XCUITest's own gestures press
/// one finger at a point, or pinch around the middle of an element, and the map's middle is
/// under the sheet: so this builds the touches with the classes XCUITest's own gestures are made
/// of (`XCSynthesizedEventRecord`, `XCPointerEventPath`). They are not public; this file is only
/// ever built into the touch tests.
enum Touch {
    typealias Path = [(point: CGPoint, at: TimeInterval)]

    /// One finger from a point to another, in steps of a sixtieth of a second.
    static func line(from: CGPoint, to: CGPoint, over seconds: TimeInterval, hold: TimeInterval = 0.05) -> Path {
        let steps = max(2, Int(seconds * 60))
        var path: Path = [(from, 0)]
        for step in 1...steps {
            let t = Double(step) / Double(steps)
            path.append((CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t), hold + seconds * t))
        }
        return path
    }

    /// Two fingers that start at the two points and move apart (`by` over 1) or together, around the point between them.
    /// Both fingers land at the same moment. A second finger that lands later is not tried: made
    /// this way it never zooms a map, not even a bare one with nothing over it, so it says nothing about the app.
    static func pinch(_ first: CGPoint, _ second: CGPoint, by scale: CGFloat, over seconds: TimeInterval) -> [Path] {
        let centre = CGPoint(x: (first.x + second.x) / 2, y: (first.y + second.y) / 2)
        func end(_ point: CGPoint) -> CGPoint {
            CGPoint(x: centre.x + (point.x - centre.x) * scale, y: centre.y + (point.y - centre.y) * scale)
        }
        return [line(from: first, to: end(first), over: seconds), line(from: second, to: end(second), over: seconds)]
    }

    static func perform(_ fingers: [Path]) {
        guard let recordClass = NSClassFromString("XCSynthesizedEventRecord") as? NSObject.Type, let pathClass = NSClassFromString("XCPointerEventPath") as? NSObject.Type else {
            return XCTFail("This Xcode has no XCSynthesizedEventRecord")
        }
        typealias InitRecord = @convention(c) (AnyObject, Selector, NSString, Int) -> AnyObject
        typealias InitPath = @convention(c) (AnyObject, Selector, CGPoint, Double) -> AnyObject
        typealias Move = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Void
        typealias Lift = @convention(c) (AnyObject, Selector, Double) -> Void
        typealias Add = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        typealias Synthesize = @convention(c) (AnyObject, Selector, UnsafeMutablePointer<NSError?>?) -> Bool

        func method<T>(_ type: AnyClass, _ name: String, as: T.Type) -> (T, Selector) {
            let selector = NSSelectorFromString(name)
            return (unsafeBitCast(class_getMethodImplementation(type, selector), to: T.self), selector)
        }
        func allocated(_ type: NSObject.Type) -> AnyObject {
            type.perform(NSSelectorFromString("alloc")).takeUnretainedValue()
        }

        let (initRecord, initRecordSelector) = method(recordClass, "initWithName:interfaceOrientation:", as: InitRecord.self)
        let record = initRecord(allocated(recordClass), initRecordSelector, "fingers" as NSString, 1)
        let (initPath, initPathSelector) = method(pathClass, "initForTouchAtPoint:offset:", as: InitPath.self)
        let (move, moveSelector) = method(pathClass, "moveToPoint:atOffset:", as: Move.self)
        let (lift, liftSelector) = method(pathClass, "liftUpAtOffset:", as: Lift.self)
        let (add, addSelector) = method(recordClass, "addPointerEventPath:", as: Add.self)
        for finger in fingers {
            guard let first = finger.first, let last = finger.last else { continue }
            let path = initPath(allocated(pathClass), initPathSelector, first.point, first.at)
            for step in finger.dropFirst() { move(path, moveSelector, step.point, step.at) }
            lift(path, liftSelector, last.at + 0.02)
            add(record, addSelector, path)
        }
        let (synthesize, synthesizeSelector) = method(recordClass, "synthesizeWithError:", as: Synthesize.self)
        var error: NSError?
        if !synthesize(record, synthesizeSelector, &error) { XCTFail("The touches could not be made: \(String(describing: error))") }
    }
}
