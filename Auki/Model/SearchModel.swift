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

/// The app's one flow: a position from the device, the nearest pharmacies from the tiles, and
/// the walking times to them from Apple.
///
/// The position lives here, in memory, for as long as the results are on screen. It is not
/// written anywhere. It goes into one request: the walking times, to Apple (`AppleWalking`).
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

    private let store: TileStore
    private let locator: Locator
    private let walking: WalkingSource
    private let walkingWait: Double
    /// Apple's answers by pharmacy id, in memory, for the next search from about the same place (`Walking.Remembered`).
    private var remembered: [String: Walking.Remembered] = [:]
    private let clock: @Sendable () -> Int

    init(
        store: TileStore = TileStore(),
        locator: Locator? = nil,
        walking: WalkingSource = AppleWalking(),
        walkingWait: Double = Walking.waitSeconds,
        clock: @escaping @Sendable () -> Int = AppClock.now
    ) {
        self.store = store
        self.locator = locator ?? Locator()
        self.walking = walking
        self.walkingWait = walkingWait
        self.clock = clock
    }

    /// Asks the device for its position and finds the nearest pharmacies. Results already on
    /// screen stay there until the new ones come.
    func search() async {
        guard phase != .locating, phase != .searching, !isRefreshing else { return }
        let hadResults = phase == .results
        if hadResults { isRefreshing = true } else { phase = .locating }
        defer { isRefreshing = false }

        do {
            let fix = try await locator.current()
            if !hadResults { phase = .searching }
            try await find(from: fix.position)
            positionIsApproximate = fix.approximate
        } catch let failure as Locator.Failure {
            switch failure {
            case .denied: phase = .problem(.denied)
            case .unavailable: phase = .problem(.unavailable)
            case .timeout: phase = .problem(.timeout)
            }
        } catch TileStore.Failure.offline {
            phase = .problem(.offline)
        } catch is CancellationError {
            if !hadResults { phase = .first }
        } catch {
            phase = .problem(.failed)
        }
    }

    func find(from position: LatLon) async throws {
        let now = clock()
        var nearest = try await store.nearest(to: position, count: Config.nearCount, radius: Config.nearRadius)
        if nearest.isEmpty {
            nearest = try await store.nearest(to: position, count: Config.widerCount, radius: Config.widerRadius)
        }
        guard !nearest.isEmpty else {
            phase = .problem(try await store.covers(position) ? .none : .notCovered)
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

        self.position = position
        found = ordered
        self.walks = walks
        farOpen = far
        searchedAt = now
        if let selectedID, !nearest.contains(where: { $0.pharmacy.id == selectedID }) { self.selectedID = nil }
        phase = .results
    }

    #if DEBUG
    /// Debug builds only: puts a problem on screen, to look at its view (`DebugOptions`).
    func show(_ problem: Problem) {
        phase = .problem(problem)
    }
    #endif

    func listing(at now: Int) -> Listing {
        Listing(found: found, farOpen: farOpen, walks: walks, now: now)
    }

    /// Walking times to the nearest twenty, from Apple. They have a second and a half: if they
    /// haven't all come by then, or Apple has no walking route to any of them, the answer is nil,
    /// the list is shown by straight line and says so, and what comes later is dropped. Answers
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
            let fresh: [Walking.Answer]? = await withTaskGroup(of: [Walking.Answer]?.self) { group in
                group.addTask { await source.walks(from: from, to: destinations) }
                group.addTask {
                    try? await Task.sleep(for: .seconds(wait))
                    return nil
                }
                // Whichever comes first: the answers, or the end of the wait. The other is called off.
                let first = await group.next() ?? nil
                group.cancelAll()
                return first
            }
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
    /// Debug builds only: how long the walking times took, for measuring them in the Simulator. Nothing about the position.
    private static let log = Logger(subsystem: "io.github.tilapit.auki", category: "walking")
    #endif
}
