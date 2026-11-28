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
        do {
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first, let place = Self.place(of: item, query: query) else { return .notFound }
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

    /// The place's own name, with the town after it when that says more: "Kamppi, Helsinki".
    private static func place(of item: MKMapItem, query: String) -> Place? {
        let coordinate: CLLocationCoordinate2D
        let town: String?
        if #available(iOS 26, *) {
            coordinate = item.location.coordinate
            town = item.addressRepresentations?.cityName
        } else {
            coordinate = item.placemark.coordinate
            town = item.placemark.locality
        }
        guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }
        let own = item.name ?? town ?? query
        let name = if let town, !town.isEmpty, own.range(of: town, options: [.caseInsensitive, .diacriticInsensitive]) == nil { "\(own), \(town)" } else { own }
        return Place(name: name, position: LatLon(lat: coordinate.latitude, lon: coordinate.longitude))
    }
}
