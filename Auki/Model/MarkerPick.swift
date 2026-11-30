import CoreGraphics

/// Which pharmacy a tap on the map means. Pure: the map gives the points, this picks.
///
/// The markers themselves take no touch. A marker that did, as a button, kept every touch that
/// began on it: a pan or a pinch with one finger on a marker never reached the map, and the
/// pinch pressed the marker instead. So a finger that lands on a marker is the map's, as
/// everywhere else, and only a tap picks: the pharmacy whose disc the tap is in.
enum MarkerPick {
    /// A marker as the map shows it: where its middle is, in the map's own points.
    struct Marker: Equatable {
        var id: String
        var centre: CGPoint
        var selected = false
    }

    /// The radius of what a marker shows: its disc, 30 points across; the picked one's disc is
    /// 40 across, with a ring 4 points outside it (`MapMarker`). Not the halo, and not the
    /// 44 points the marker is laid out in.
    static func radius(selected: Bool) -> CGFloat { selected ? 24 : 15 }

    /// The marker a tap at `point` picks: one whose disc holds the point; of several, the one
    /// whose middle is nearest; of two as near, the one drawn later, which lies on top. Nil when
    /// the tap is on no disc: beside a marker, in the halo, on bare map.
    static func marker(at point: CGPoint, among markers: [Marker]) -> String? {
        var best: (id: String, distance: CGFloat)?
        for marker in markers {
            let distance = hypot(point.x - marker.centre.x, point.y - marker.centre.y)
            guard distance <= radius(selected: marker.selected) else { continue }
            if best == nil || distance <= best!.distance { best = (marker.id, distance) }
        }
        return best?.id
    }

    /// A tap this far from every marker's middle, or farther, is off the markers. Nearer than
    /// that it may be a finger that missed one, and it does nothing.
    static let clear: CGFloat = 30

    /// True when a tap at `point` is on bare map.
    static func isOff(_ point: CGPoint, among markers: [Marker]) -> Bool {
        markers.allSatisfy { hypot(point.x - $0.centre.x, point.y - $0.centre.y) > max(clear, radius(selected: $0.selected)) }
    }
}
