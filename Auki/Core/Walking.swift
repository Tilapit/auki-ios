import Foundation

/// A walk to one pharmacy: how far along the streets, how long, and which way.
struct Walk: Equatable, Sendable {
    var meters: Double
    var seconds: Double
    /// The way, as Apple's answer draws it: from the street nearest the position to the one
    /// nearest the pharmacy. The map draws it as the route (`RouteLine`). Nil when the answer had none.
    var path: [LatLon]? = nil

    /// Whole minutes, rounded up: the number says whether one gets there before closing, and
    /// "3 min" must not mean three and a half. Never less than one.
    var minutes: Int { Walking.minutes(seconds) }
}

/// Walking times as the app handles them: the web's `lib/walking.ts` and the rule of PLAN.md
/// 7.1, step 5, with Apple's walking directions where the web asks openrouteservice through
/// its own server. Pure: `AppleWalking` asks, and the tests call these with answers of their own.
///
/// - The nearest twenty by straight line are asked about, as the web asks.
/// - The list waits a second and a half. If the answers have not all come by then, it is
///   shown by straight line and says so, and the answers that come later are dropped: the
///   list is never reordered.
/// - A walk is never taken to be shorter than the straight line at walking speed.
/// - A pharmacy with no walking route comes after all that have one.
enum Walking {
    /// How long the list waits for walking times before it goes on by straight line.
    static let waitSeconds = 1.5

    /// As many as a search has candidates: the nearest twenty, as the web asks (`MAX_DESTINATIONS`).
    static let maxDestinations = 20

    /// openrouteservice's walking speed, 5 km/h, in metres a second: the floor the web holds every walk to.
    static let metersPerSecond = 5000.0 / 3600

    /// What came back for one pharmacy.
    enum Answer: Equatable, Sendable {
        case walk(Walk)
        /// Apple has no walking route there: an island, a fenced yard.
        case noRoute
        /// No answer that can be read: it failed, or it did not come in time.
        case unknown
    }

    /// Apple counts every pharmacy asked about as a request of its own, and an app that asks for
    /// much more than twenty a minute gets no answers for a while. So an answer is kept in memory
    /// and used again for a search from about the same place: "Päivitä" pressed where one stands
    /// asks Apple for nothing. The web keeps its walking times until a walk of 300 m.
    struct Remembered: Equatable, Sendable {
        var from: LatLon
        var answer: Answer
        /// Epoch seconds.
        var at: Int
    }

    static let reuseWithinMeters = 30.0
    static let reuseForSeconds = 10 * 60

    /// The answer kept for a pharmacy, if it was for about the same place and is recent. Only an
    /// answer that says something is kept: a walk, or that there is no walking route.
    static func reusable(_ remembered: Remembered?, from position: LatLon, now: Int) -> Answer? {
        guard let remembered, remembered.answer != .unknown,
              now - remembered.at >= 0, now - remembered.at < reuseForSeconds,
              Geo.distanceMeters(remembered.from, position) <= reuseWithinMeters else { return nil }
        return remembered.answer
    }

    static func minutes(_ seconds: Double) -> Int {
        guard seconds.isFinite else { return 1 }
        return max(1, Int((seconds / 60).rounded(.up)))
    }

    /// About a metre: as exact as the tiles' own coordinates, and no more of the position than the walk needs.
    static func rounded(_ position: LatLon) -> LatLon {
        LatLon(lat: (position.lat * 1e5).rounded() / 1e5, lon: (position.lon * 1e5).rounded() / 1e5)
    }

    /// A walk is never shorter than the straight line. A route is measured between the nearest
    /// points of the street network, so for a position in a park or a pharmacy inside a block
    /// it can come out shorter: then the straight line, at walking speed, is the least it can be.
    static func atLeastStraight(_ walk: Walk, straight meters: Double) -> Walk {
        Walk(meters: max(walk.meters, meters.rounded()), seconds: max(walk.seconds, (meters / metersPerSecond).rounded()), path: walk.path)
    }

    /// The walks by pharmacy id, from one answer per candidate in the order they were asked about.
    /// Nil when there is no walking order to show: an answer is missing or can't be read, or no
    /// candidate has a walking route at all. A walk that came back as a number that is no
    /// number counts as one that can't be read.
    static func walks(_ answers: [Answer], for candidates: [Found]) -> [String: Walk]? {
        let asked = min(candidates.count, maxDestinations)
        guard answers.count == asked else { return nil }
        var byID: [String: Walk] = [:]
        for (index, answer) in answers.enumerated() {
            switch answer {
            case .walk(let walk):
                guard walk.meters.isFinite, walk.seconds.isFinite, walk.meters >= 0, walk.seconds >= 0 else { return nil }
                byID[candidates[index].pharmacy.id] = atLeastStraight(walk, straight: candidates[index].meters)
            case .noRoute:
                continue
            case .unknown:
                return nil
            }
        }
        return byID.isEmpty ? nil : byID
    }

    /// The order of the list: by walking time, which is what the rows lead with; among equals by
    /// walking distance, then by straight line. A candidate without a walking route comes after
    /// all that have one, so a pharmacy across a river or a railway drops to where it belongs.
    /// Without walking times the straight-line order stands.
    static func ordered(_ candidates: [Found], by walks: [String: Walk]?) -> [Found] {
        guard let walks else { return candidates }
        return candidates.enumerated()
            .sorted { a, b in
                let first = walks[a.element.pharmacy.id], second = walks[b.element.pharmacy.id]
                guard let first, let second else {
                    if first != nil { return true }
                    if second != nil { return false }
                    return a.offset < b.offset
                }
                if first.seconds != second.seconds { return first.seconds < second.seconds }
                if first.meters != second.meters { return first.meters < second.meters }
                return a.offset < b.offset
            }
            .map(\.element)
    }
}
