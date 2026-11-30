import CoreLocation
import MapKit

/// A place found by its name: what to call it, and where it is.
struct Place: Equatable, Sendable {
    var name: String
    var position: LatLon
}

/// Finds a place by the name the user typed. The app's is Apple's; a test gives answers of its own.
protocol PlaceFinding: Sendable {
    func place(named query: String) async -> PlaceFinder.Answer
}

/// Place search with MapKit's own search (`MKLocalSearch`): for when the device's position is
/// refused or can't be had, or the user would rather name a place (PLAN.md 7.5, "Place search").
///
/// It runs when the name is submitted, never while it is typed: the web's search may not
/// suggest as one types (Nominatim's rules), and this one keeps the same manner. What goes to
/// Apple is the name as typed, and nothing else: the device's position is not asked for.
struct PlaceFinder: PlaceFinding {
    enum Answer: Equatable, Sendable {
        case found(Place)
        case notFound
        case offline
        case failed
    }

    func place(named query: String) async -> Answer {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        // A town, a district, a street or an address, and places people name: a station, a square.
        request.resultTypes = [.address, .pointOfInterest]
        let search = Search(MKLocalSearch(request: request))
        do {
            // Called off, Apple's search ends at once with an error: `SearchModel` then drops the answer.
            let response = try await withTaskCancellationHandler {
                try await search.value.start()
            } onCancel: {
                search.value.cancel()
            }
            let items = response.mapItems
            guard let index = Self.choice(among: items.map { (name: $0.name, town: Self.town(of: $0)) }), let place = Self.place(of: items[index], query: query) else { return .notFound }
            return .found(place)
        } catch let error as MKError where error.code == .placemarkNotFound {
            return .notFound
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            return .offline
        } catch let error as NSError where error.domain == NSURLErrorDomain {
            return .offline
        } catch {
            return .failed
        }
    }

    /// `MKLocalSearch` is not marked as safe to share, and its `cancel()` is: the box lets the
    /// cancellation handler reach it.
    private final class Search: @unchecked Sendable {
        let value: MKLocalSearch
        init(_ value: MKLocalSearch) { self.value = value }
    }

    /// Which of the places Apple gives for a name: the first, unless one of them is a town of
    /// its own name, which then comes before any other place of that name. "Lissabon" typed in
    /// Finnish is first a place called Lissabon in Simo, Finland, and second the capital of
    /// Portugal (measured 30 Nov 2026): the capital is meant.
    static func choice(among places: [(name: String?, town: String?)]) -> Int? {
        places.firstIndex { place in
            guard let name = place.name, let town = place.town, !name.isEmpty else { return false }
            return name.compare(town, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        } ?? places.indices.first
    }

    private static func town(of item: MKMapItem) -> String? {
        if #available(iOS 26, *) {
            item.addressRepresentations?.cityName
        } else {
            item.placemark.locality
        }
    }

    /// The place's own name, with the town after it when that says more: "Kamppi, Helsinki".
    private static func place(of item: MKMapItem, query: String) -> Place? {
        let coordinate: CLLocationCoordinate2D
        let town = town(of: item)
        if #available(iOS 26, *) {
            coordinate = item.location.coordinate
        } else {
            coordinate = item.placemark.coordinate
        }
        guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
        let own = item.name ?? town ?? query
        let name = if let town, !town.isEmpty, own.range(of: town, options: [.caseInsensitive, .diacriticInsensitive]) == nil { "\(own), \(town)" } else { own }
        return Place(name: name, position: LatLon(lat: coordinate.latitude, lon: coordinate.longitude))
    }
}
