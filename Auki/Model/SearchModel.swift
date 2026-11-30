import Foundation
import Observation
import os

/// What can stand in the way of a result.
enum Problem: Equatable, Sendable {
    case denied
    case unavailable
    case timeout
    case offline
    case failed
    /// Nothing within 50 km in a covered country.
    case none
    /// The position is outside the covered countries.
    case notCovered
}

/// The app's one flow: a position, from the device or from a place's name, the nearest
/// pharmacies from the tiles, and the walking times to them from Apple.
///
/// The position lives here, in memory, for as long as the results are on screen. It is not
/// written anywhere. It goes into one request: the walking times, to Apple (`AppleWalking`).
/// A place's name goes to Apple's own search, and nothing else with it (`PlaceFinder`).
@MainActor
@Observable
final class SearchModel {
    enum Phase: Equatable {
        /// The first window: nothing has been asked yet.
        case first
        case locating
        case searching
        case results
        case problem(Problem)
        /// The place search. With a problem: why the user is here instead of on the map, when the
        /// device's position was refused or could not be had (PLAN.md section 5, "Place search").
        case place(Problem?)
    }

    /// What the last name typed into the place search came to.
    enum Lookup: Equatable {
        case idle
        /// Being looked for, or the pharmacies around it are.
        case finding(String)
        case notFound(String)
        case offline(String)
        case failed(String)
        /// Neither the place nor the pharmacies around it came within the time the search is given.
        case timedOut(String)
    }

    /// Where the position of the results came from: the device, or a searched place.
    private enum Way: Equatable {
        case device
        case place(Place)
    }

    private(set) var phase: Phase = .first
    private(set) var position: LatLon?
    /// True when the user allows only an approximate position: the distances may then be off by kilometres.
    private(set) var positionIsApproximate = false
    /// The pharmacies found, in the order the list shows them: by walking time when `walks` came, by straight line otherwise.
    private(set) var found: [Found] = []
    /// The walking times by pharmacy id, or nil when the list is by straight line: they didn't
    /// come within a second and a half, or Apple had none to give. Never replaced while the
    /// results are on screen, so the list is never reordered.
    private(set) var walks: [String: Walk]?
    /// When nothing nearby was open at the time of the search: the nearest open one within 30 km.
    private(set) var farOpen: Found?
    /// When the results on screen were found, epoch seconds.
    private(set) var searchedAt: Int?
    /// True while a search runs behind results that are already on screen.
    private(set) var isRefreshing = false
    /// The pharmacy picked from the list or the map.
    var selectedID: String?
    /// The place the results are from, when it was searched by its name. Nil when they are from the device's position.
    private(set) var place: Place?
    /// The place search's last lookup.
    private(set) var lookup: Lookup = .idle
    /// The way the last search went, for "Yritä uudelleen" and "Päivitä".
    private var way: Way = .device
    /// Where "Takaisin" leads from the place search: back to the results, when it was opened from them.
    private var placeSearchFromResults = false

    private let store: TileStore
    private let locator: Locator
    private let walking: WalkingSource
    private let walkingWait: Double
    private let places: PlaceFinding
    /// How long a place search may take in all, in seconds (`searchPlace`). A test gives its own, and changes it between two searches.
    var placeLimit: Double
    /// Apple's answers by pharmacy id, in memory, for the next search from about the same place (`Walking.Remembered`).
    private var remembered: [String: Walking.Remembered] = [:]
    private let clock: @Sendable () -> Int

    init(
        store: TileStore = TileStore(),
        locator: Locator? = nil,
        walking: WalkingSource = AppleWalking(),
        walkingWait: Double = Walking.waitSeconds,
        places: PlaceFinding = PlaceFinder(),
        placeLimit: Double = Config.placeSearchSeconds,
        clock: @escaping @Sendable () -> Int = AppClock.now
    ) {
        self.store = store
        self.locator = locator ?? Locator()
        self.walking = walking
        self.walkingWait = walkingWait
        self.places = places
        self.placeLimit = placeLimit
        self.clock = clock
    }

    /// Asks the device for its position and finds the nearest pharmacies. Results already on
    /// screen stay there until the new ones come.
    func search() async {
        guard phase != .locating, phase != .searching, !isRefreshing, !isFindingPlace else { return }
        let hadResults = phase == .results
        if hadResults { isRefreshing = true } else { phase = .locating }
        defer { isRefreshing = false }
        way = .device

        do {
            let fix = try await locator.current()
            if !hadResults { phase = .searching }
            try await find(from: fix.position, approximate: fix.approximate)
        } catch let failure as Locator.Failure {
            // Every location problem lands in the place search, with a note that says what it was.
            lookup = .idle
            placeSearchFromResults = false
            switch failure {
            case .denied: phase = .place(.denied)
            case .unavailable: phase = .place(.unavailable)
            case .timeout: phase = .place(.timeout)
            }
        } catch TileStore.Failure.offline {
            phase = .problem(.offline)
        } catch is CancellationError {
            if !hadResults { phase = .first }
        } catch {
            phase = .problem(.failed)
        }
    }

    /// "Päivitä" in the results: the device's position again, or the searched place again.
    func refresh() async {
        guard case .place(let place) = way else { return await search() }
        guard phase == .results, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        await look(around: place)
    }

    /// "Yritä uudelleen" after a problem: the same way as the last search.
    func retry() async {
        guard case .place(let place) = way else { return await search() }
        phase = .searching
        await look(around: place)
    }

    // MARK: The place search

    /// True when the last search was for a place typed by name.
    var searchedByName: Bool {
        if case .place = way { true } else { false }
    }

    private var isFindingPlace: Bool {
        if case .finding = lookup { true } else { false }
    }

    /// Opens the place search, from the first window or the results.
    func openPlaceSearch() {
        guard !isFindingPlace else { return }
        placeSearchFromResults = phase == .results
        lookup = .idle
        phase = .place(nil)
    }

    /// "Takaisin": to the results it was opened from, or to the first window.
    func closePlaceSearch() {
        guard !isFindingPlace else { return }
        lookup = .idle
        phase = placeSearchFromResults && !found.isEmpty ? .results : .first
    }

    /// Looks the name up when it is submitted, then the pharmacies around the place. A name that
    /// isn't found stays in the field, and the view says which name it looked for.
    ///
    /// The two together have `placeLimit` seconds. After that the view says the search didn't
    /// answer and offers to try again: "Haetaan paikkaa…" never stands there for good. What the
    /// search that was given up brings later is dropped.
    func searchPlace(_ typed: String) async {
        let query = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard case .place = phase, !query.isEmpty, !isFindingPlace, !isRefreshing else { return }
        lookup = .finding(query)
        let attempt = Task { await self.lookUp(query) }
        if let outcome = await Deadline.value(within: placeLimit, of: { await attempt.value }) {
            lookup = outcome
        } else {
            attempt.cancel()
            #if DEBUG
            Self.placeLog.debug("place: given up after \(self.placeLimit) s")
            #endif
            // The results may have come at the very moment the time ran out: then they stand.
            if case .place = phase { lookup = .timedOut(query) } else { lookup = .idle }
        }
    }

    /// One search for a place and the pharmacies around it, and what the place search shows after it.
    private func lookUp(_ query: String) async -> Lookup {
        let started = ContinuousClock.now
        let answer = await places.place(named: query)
        // Given up meanwhile: nothing of it goes on screen.
        guard !Task.isCancelled else { return .idle }
        #if DEBUG
        let word = switch answer { case .found: "found"; case .notFound: "not found"; case .offline: "offline"; case .failed: "failed" }
        Self.placeLog.debug("place: \(word, privacy: .public) after \(Self.ms(started.duration(to: .now))) ms")
        #endif
        switch answer {
        case .found(let place):
            let before = way
            way = .place(place)
            await look(around: place)
            if Task.isCancelled { way = before }
            #if DEBUG
            Self.placeLog.debug("place: results after \(Self.ms(started.duration(to: .now))) ms in all")
            #endif
            return .idle
        case .notFound:
            return .notFound(query)
        case .offline:
            return .offline(query)
        case .failed:
            return .failed(query)
        }
    }

    /// The pharmacies around a searched place. Its position is not the user's: nothing is approximate about it.
    private func look(around place: Place) async {
        do {
            try await find(from: place.position, place: place)
        } catch TileStore.Failure.offline {
            if !Task.isCancelled { phase = .problem(.offline) }
        } catch is CancellationError {
            // Called off: back in the place search, as it stands there.
            if case .place = phase {} else if phase != .results { phase = .place(nil) }
        } catch {
            // A search that was given up fails as called off, whatever its last request said.
            if !Task.isCancelled { phase = .problem(.failed) }
        }
    }

    // MARK: The search

    func find(from position: LatLon, approximate: Bool = false, place: Place? = nil) async throws {
        let now = clock()
        var nearest = try await store.nearest(to: position, count: Config.nearCount, radius: Config.nearRadius)
        if nearest.isEmpty {
            nearest = try await store.nearest(to: position, count: Config.widerCount, radius: Config.widerRadius)
        }
        guard !nearest.isEmpty else {
            let covered = try await store.covers(position)
            try Task.checkCancellation()
            phase = .problem(covered ? .none : .notCovered)
            return
        }

        // Walking times for all of them, then the order they give: the list is shown once in it,
        // and never reordered afterwards (PLAN.md 7.1, step 5).
        let walks = await walks(from: position, to: nearest)
        let ordered = Walking.ordered(nearest, by: walks)

        // None of them open, or the only open ones close before a walk there would end: look
        // farther for one that is open, and that stays open long enough to be worth the trip.
        var far: Found?
        let worthTheWalk = ordered.contains { entry in
            let status = HoursStatus.of(entry.pharmacy, now: now)
            guard let walk = walks?[entry.pharmacy.id] else { return status.isOpen }
            return Ehditko.arrivesInTime(status: status, walkMin: walk.minutes, now: now)
        }
        if !worthTheWalk {
            let shown = Set(ordered.map(\.pharmacy.id))
            far = try await store.nearest(to: position, count: 1, radius: Config.openRadius) { pharmacy in
                guard !shown.contains(pharmacy.id) else { return false }
                switch HoursStatus.of(pharmacy, now: now) {
                case .open24: return true
                case .open(let closes), .soon(let closes): return closes - now >= Config.staysOpenSeconds
                default: return false
                }
            }.first
        }

        // A search that was called off puts nothing on screen, however far it got.
        try Task.checkCancellation()
        self.position = position
        positionIsApproximate = approximate
        self.place = place
        found = ordered
        self.walks = walks
        farOpen = far
        searchedAt = now
        if let selectedID, !nearest.contains(where: { $0.pharmacy.id == selectedID }) { self.selectedID = nil }
        phase = .results
    }

    #if DEBUG
    /// Debug builds only: puts a problem on screen, to look at its view (`DebugOptions`). A
    /// location problem shows the place search with its note, as it does in the flow.
    func show(_ problem: Problem) {
        switch problem {
        case .denied, .unavailable, .timeout: phase = .place(problem)
        default: phase = .problem(problem)
        }
    }

    /// Debug builds only: the place search with what a lookup came to, without looking anything up.
    func show(lookup: Lookup) {
        phase = .place(nil)
        self.lookup = lookup
    }
    #endif

    func listing(at now: Int) -> Listing {
        Listing(found: found, farOpen: farOpen, walks: walks, now: now)
    }

    /// Walking times to the nearest twenty, from Apple. They have a second and a half: if they
    /// haven't all come by then, or Apple has no walking route to any of them, the answer is nil,
    /// the list is shown by straight line and says so, and what comes later is dropped (`Deadline`). Answers
    /// kept from a search a moment ago at about the same place are used again, not asked for.
    private func walks(from position: LatLon, to candidates: [Found]) async -> [String: Walk]? {
        let asked = Array(candidates.prefix(Walking.maxDestinations))
        let from = Walking.rounded(position)
        let now = clock()
        var answers = asked.map { Walking.reusable(remembered[$0.pharmacy.id], from: from, now: now) }
        let missing = answers.indices.filter { answers[$0] == nil }
        let started = ContinuousClock.now

        if !missing.isEmpty {
            let destinations = missing.map { asked[$0].pharmacy.position }
            let source = walking
            let wait = walkingWait
            // Whichever comes first: the answers, or the end of the wait. The wait ends on time
            // whatever the source does: a task group here would wait for the source to end too.
            let fresh = await Deadline.value(within: wait) { await source.walks(from: from, to: destinations) }
            for (offset, index) in missing.enumerated() {
                let answer = fresh.flatMap { $0.indices.contains(offset) ? $0[offset] : nil } ?? .unknown
                answers[index] = answer
                if answer != .unknown {
                    remembered[asked[index].pharmacy.id] = Walking.Remembered(from: from, answer: answer, at: now)
                }
            }
        }

        let walks = Walking.walks(answers.map { $0 ?? .unknown }, for: asked)
        #if DEBUG
        let took = started.duration(to: .now)
        let count = answers.filter { if case .walk = $0 { true } else { false } }.count
        Self.log.debug("walking: \(count) of \(asked.count) walks, \(asked.count - missing.count) kept from before, after \(took.components.seconds * 1000 + took.components.attoseconds / 1_000_000_000_000_000) ms, list \(walks == nil ? "by straight line" : "on foot", privacy: .public)")
        #endif
        return walks
    }

    #if DEBUG
    private static let placeLog = Logger(subsystem: "io.github.tilapit.auki", category: "place")
    private static func ms(_ duration: Duration) -> Int64 {
        duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000
    }

    /// Debug builds only: how long the walking times took, for measuring them in the Simulator. Nothing about the position.
    private static let log = Logger(subsystem: "io.github.tilapit.auki", category: "walking")
    #endif
}
