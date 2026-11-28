import Foundation

/// The walking route the map draws (PLAN.md 7.1, step 7), as the web picks it (`routeTo` in
/// `components/ResultsView.tsx`) and joins it (`routeLine` in `lib/walking.ts`). Pure: the map
/// draws what these give.
///
/// The line is the one Apple's walking answer for that pharmacy already carries (`Walk.path`),
/// so drawing it asks Apple for nothing more.
enum RouteLine {
    /// The pharmacy the route goes to: the one whose sheet is open, whatever its status; with
    /// none open, the nearest open one, when a walk there still ends before it closes. Only when
    /// the list is on foot, only to a pharmacy Apple gave a walking route to, and only within a
    /// walk, 3 km in a straight line, as the route button's own rule.
    static func target(in listing: Listing, selectedID: String?) -> Row? {
        guard listing.onFoot else { return nil }
        let target: Row?
        if let selectedID {
            target = listing.all.first { $0.id == selectedID }
        } else if let lead = listing.lead, !listing.leadIsFar, !lead.tooLate {
            target = lead
        } else {
            target = nil
        }
        guard let target, let path = target.walk?.path, !path.isEmpty, Handoff.withinWalk(target.meters) else { return nil }
        return target
    }

    /// The route from the position to the pharmacy. Apple's line begins and ends on the street
    /// network, a little way from both, so the two ends are joined to it.
    static func line(from position: LatLon, path: [LatLon], to pharmacy: LatLon) -> [LatLon] {
        [position] + path.filter { $0.lat.isFinite && $0.lon.isFinite } + [pharmacy]
    }

    /// The pharmacy whose marker has the halo: the nearest open one, among the rows or the farther
    /// one the wider search found. None when nothing is open.
    static func halo(in listing: Listing) -> Row? {
        listing.lead
    }
}
