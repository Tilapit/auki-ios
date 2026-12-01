import Foundation

/// One pharmacy as a row shows it at one moment.
struct Row: Identifiable, Equatable, Sendable {
    var pharmacy: TilePharmacy
    /// Straight-line distance from the position searched from.
    var meters: Double
    var status: HoursStatus
    /// True when the street tells it apart from another pharmacy of the same name, or it has no name.
    var showsStreet = false
    /// The walk there, when the list has walking times. Only the list's own rows have one: the
    /// farther open pharmacy shows a straight line, labelled as such.
    var walk: Walk?
    /// Open, but closed by the time a walk there ends: not a way forward.
    var tooLate = false

    var id: String { pharmacy.id }

    /// Which of the four glyph shapes the status gets. Shape, not colour, carries the state.
    var glyph: CrossGlyph.Kind {
        switch status {
        case .open, .open24: .open
        case .soon: .soon
        case .closed: .closed
        default: .unknown
        }
    }
}

extension Row {
    /// Old hours at `now`, on the pharmacy's own calendar (`CheckedHours`).
    func checkedLongAgo(at now: Int) -> Bool {
        CheckedHours.longAgo(checkDate: pharmacy.checkDate, status: status, today: Zone.date(now, zone: pharmacy.zone))
    }
}

/// What the results show at one moment: the pharmacies found, each with its status at
/// `now`, and which of them leads. Pure: the views build one every minute from what the
/// search found, so a status changes on screen without a new search.
struct Listing: Equatable, Sendable {
    /// Every pharmacy found nearby, nearest first.
    var rows: [Row]
    /// The nearest one that is open now: among the rows, or else the farther one the wider search found.
    var lead: Row?
    /// True when the lead is not one of the rows: nothing nearby is open and it is farther away.
    var leadIsFar = false
    /// When nothing nearby is open: the row that opens first.
    var firstToOpen: Row?
    /// How many of the rows are open now.
    var openCount: Int
    /// True when none of the data may be read any more (older than seven days, or outside its
    /// window). Then nothing reads open, and the view says how old the data is.
    var isStale: Bool
    /// When the oldest data on screen was fetched from OpenStreetMap.
    var fetched: Int?
    /// True when the rows are in walking order and have their walks; false when the distances are straight lines.
    var onFoot: Bool
    /// Ehditkö for the pharmacy that leads, when its walk is known: a timeline when it closes
    /// within the hour, a warning when the walk would end at closing time or after it.
    var ehditko: Ehditko.Answer = .none
    /// After the one that leads: the next open one a walk still reaches in time, among the rows,
    /// or else the farther open one. "Ei varastossa? Seuraava auki", and the way forward when the
    /// walk to the one that leads ends too late.
    var nextOpen: Row?

    /// `found` in the order to show, which `Walking.ordered` gives; `walks` by pharmacy id, or
    /// nil when the list is by straight line.
    init(found: [Found], farOpen: Found? = nil, walks: [String: Walk]? = nil, now: Int) {
        var names: [String: Int] = [:]
        for entry in found { names[entry.pharmacy.name?.lowercased() ?? "", default: 0] += 1 }

        onFoot = walks != nil
        rows = found.map { entry in
            let key = entry.pharmacy.name?.lowercased() ?? ""
            let status = HoursStatus.of(entry.pharmacy, now: now)
            let walk = walks?[entry.pharmacy.id]
            return Row(
                pharmacy: entry.pharmacy,
                meters: entry.meters,
                status: status,
                showsStreet: entry.pharmacy.name == nil || (names[key] ?? 0) > 1,
                walk: walk,
                tooLate: walk.map { status.isOpen && !Ehditko.arrivesInTime(status: status, walkMin: $0.minutes, now: now) } ?? false
            )
        }
        openCount = rows.filter(\.status.isOpen).count
        isStale = !rows.isEmpty && rows.allSatisfy { $0.status == .stale }
        fetched = found.map(\.pharmacy.generated).min()

        // The far one was open when it was found. It is offered only for as long as it still is.
        let far: Row? = farOpen.flatMap { farOpen in
            let status = HoursStatus.of(farOpen.pharmacy, now: now)
            guard status.isOpen, !found.contains(where: { $0.pharmacy.id == farOpen.pharmacy.id }) else { return nil }
            return Row(pharmacy: farOpen.pharmacy, meters: farOpen.meters, status: status, showsStreet: true)
        }

        if let nearestOpen = rows.first(where: \.status.isOpen) {
            // The nearest open one leads even when a walk there ends too late: the card then says
            // so, and offers the next one that a walk still reaches in time.
            lead = nearestOpen
            if let walk = nearestOpen.walk {
                ehditko = Ehditko.answer(status: nearestOpen.status, walkMin: walk.minutes, now: now)
            }
            nextOpen = rows.first { $0.id != nearestOpen.id && $0.status.isOpen && !$0.tooLate } ?? far
        } else if let far {
            lead = far
            leadIsFar = true
        }

        if openCount == 0 {
            firstToOpen = rows
                .compactMap { row -> (Row, Int)? in
                    if case .closed(let opens?) = row.status { return (row, opens) }
                    return nil
                }
                .min { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.meters < $1.0.meters }?
                .0
        }
    }

    /// Where the country's duty lookup goes in the card, in a country where pharmacies take turns
    /// out of hours: the web's `dutyPlace`. The reason is always the state of the doors nearby,
    /// never the clock.
    enum DutyPlace: Equatable {
        /// Nothing nearby is open, as far as hours can say: the lookup comes before everything else.
        case lead
        /// The card's own answer stays first, and the lookup is one row under it.
        case row
    }

    var dutyPlace: DutyPlace? {
        guard !isStale, !rows.isEmpty else { return nil }
        guard lead != nil, !leadIsFar else { return .lead }
        if closerClosed >= 3 { return .row }
        guard case .tooLate = ehditko else { return nil }
        return rows.contains { $0.status.isOpen && !$0.tooLate } ? nil : .row
    }

    /// The rows nearer than the one that leads; all of them when nothing nearby is open.
    private var nearer: ArraySlice<Row> { rows.prefix { !$0.status.isOpen } }

    /// How many of the nearer ones are closed.
    var closerClosed: Int {
        nearer.count { row in
            if case .closed = row.status { true } else { false }
        }
    }

    /// How many of the nearer ones have hours that can't be read: the one that leads is then only the nearest known to be open.
    var closerUnknown: Int {
        nearer.count { row in
            switch row.status {
            case .missing, .unparseable, .uncertain: true
            default: false
            }
        }
    }

    /// Every pharmacy on screen: the rows, and the farther open one when the card offers it.
    var all: [Row] {
        if leadIsFar, let lead { return rows + [lead] }
        if let nextOpen, !rows.contains(where: { $0.id == nextOpen.id }) { return rows + [nextOpen] }
        return rows
    }

    /// The pharmacy the card leads with when nothing is picked: the nearest open one, or the one that opens first.
    var headed: Row? { lead ?? firstToOpen }

    /// The picked pharmacy, when it is another than the one the card leads with: the card then
    /// shows it, with the way back to the nearest. Nil when nothing is picked, when the pick is
    /// the card's own pharmacy, and when the pick is no longer among the results.
    func picked(_ id: String?) -> Row? {
        guard let id, id != headed?.id else { return nil }
        return all.first { $0.id == id }
    }

    /// The next open pharmacy other than this one, for "Ei varastossa?" in its details: the web's `nextFor`.
    func nextOpen(after row: Row) -> Row? {
        all.first { $0.id != row.id && $0.status.isOpen && !$0.tooLate }
    }

    /// The place the results are named by, in the bar over the map: the one searched for, else the
    /// town the nearest agree on, in the app's language. Nil when there is neither: "Lähelläsi".
    func place(searched: String?, in language: Language) -> String? {
        searched ?? town.map { TownNames.name($0, in: language) }
    }

    /// A pharmacy's address: its street, and its town when that is not the place the results are
    /// named by, which stands over them already (the web's `cityIfElsewhere`).
    func address(of row: Row, searched: String?, in language: Language) -> String? {
        let town = row.pharmacy.city.map { TownNames.name($0, in: language) }
        let parts = [row.pharmacy.street, town == place(searched: searched, in: language) ? nil : town].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    /// The town the results are in, as the web's `placeLabel`: the one the nearest three that name
    /// a town agree on. Nil when they name none or differ, and the bar then says "Lähelläsi".
    var town: String? {
        let towns = rows.prefix(3).compactMap(\.pharmacy.city)
        guard let first = towns.first, towns.allSatisfy({ $0 == first }) else { return nil }
        return first
    }

    /// The rows under the card: everything but the pharmacies the card already shows.
    var others: [Row] {
        rows.filter { $0.id != lead?.id && $0.id != firstToOpen?.id }
    }
}
