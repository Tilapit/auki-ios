import Foundation

/// The current instant, epoch seconds. The one place the app reads the time.
enum AppClock {
    static let now: @Sendable () -> Int = {
        #if DEBUG
        return Int(Date().timeIntervalSince1970) + DebugOptions.clockOffset
        #else
        return Int(Date().timeIntervalSince1970)
        #endif
    }
}

#if DEBUG
/// Launch arguments of debug builds, for looking at a state without tapping through to it
/// (`README.md`, "Screenshots"). None of this is in a release build.
///
/// - `-now <epoch seconds>`: the app's clock starts from that moment, and runs on from it.
/// - `-autostart`: the search starts as if the button had been pressed.
/// - `-detent peek|card|half|list`: where the results sheet starts (`large` is read as `list`).
/// - `-select <n>`: with `-autostart`, the nth pharmacy of the results is picked, counting from 0: its sheet opens.
/// - `-detail large`: that sheet starts fully up, not at half the screen.
/// - `-details closed`: the pharmacy picked by `-select` is shown as it is with its sheet swiped down.
/// - `-medicine open`: the medicine sheet opens by itself over the picked pharmacy's sheet, where its country has a stock service.
/// - `-problem denied|unavailable|timeout|offline|failed|none|notCovered`: that view.
/// - `-place <name>`: the place search opens and looks the name up, as if it had been typed and
///   submitted; `-place ""` only opens it. `-select` works after it too.
/// - `-lookup timeout`: with `-place <name>`, nothing is looked up: the place search shows what
///   it says when the search for that name didn't answer in time.
/// - `-walking off`: Apple is asked nothing and no walking times come, as when they don't come
///   in time: the list is by straight line and says so.
/// - `-walkingwait <seconds>`: how long the list waits for Apple's walking times, where it is
///   a second and a half: with 0.05 they never come in time, as on a slow connection.
/// - `-home <code>`: the country of the prescription is that one, as if it had been picked in the
///   banner ("DE", "XX" for another country); `-home ""` forgets the pick, and the device's region stands.
/// - `-banner open`: the banner's details and sources start open, and are scrolled into view.
/// - `-counter ePrescription|paper|doctorSends`: the counter card opens by itself on that format,
///   where the pair has lines for it.
enum DebugOptions {
    static func value(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-\(name)"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    static func has(_ name: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains("-\(name)")
    }

    /// Where the walking times come from: Apple, or with `-walking off` nowhere.
    static var walking: WalkingSource {
        value("walking") == "off" ? NoWalking() : AppleWalking()
    }

    /// How long the list waits for the walking times: `Walking.waitSeconds`, or what `-walkingwait` says.
    static var walkingWait: Double {
        value("walkingwait").flatMap(Double.init) ?? Walking.waitSeconds
    }

    /// Answers nothing that can be read, at once.
    private struct NoWalking: WalkingSource {
        func walks(from position: LatLon, to destinations: [LatLon]) async -> [Walking.Answer] {
            Array(repeating: .unknown, count: destinations.count)
        }
    }

    static let clockOffset: Int = {
        guard let moment = value("now").flatMap({ Int($0) }) else { return 0 }
        return moment - Int(Date().timeIntervalSince1970)
    }()

    @MainActor
    static func apply(to model: SearchModel) async {
        if let home = value("home") {
            if home.isEmpty { UserDefaults.standard.removeObject(forKey: HomeCountry.key) } else { UserDefaults.standard.set(home, forKey: HomeCountry.key) }
        }
        if let problem = value("problem").flatMap(problem(named:)) {
            model.show(problem)
            return
        } else if let name = value("place") {
            model.openPlaceSearch()
            if value("lookup") == "timeout" { return model.show(lookup: .timedOut(name)) }
            if !name.isEmpty { await model.searchPlace(name) }
        } else if has("autostart") {
            await model.search()
        } else {
            return
        }
        if let index = value("select").flatMap({ Int($0) }), model.found.indices.contains(index) {
            try? await Task.sleep(for: .seconds(1))
            model.selectedID = model.found[index].pharmacy.id
        }
    }

    private static func problem(named name: String) -> Problem? {
        switch name {
        case "denied": .denied
        case "unavailable": .unavailable
        case "timeout": .timeout
        case "offline": .offline
        case "failed": .failed
        case "none": Problem.none
        case "notCovered": .notCovered
        default: nil
        }
    }
}
#endif
