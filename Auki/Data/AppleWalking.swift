import CoreLocation
import MapKit
import os

/// Where the walking times come from. The app's is Apple's; a test gives answers of its own.
protocol WalkingSource: Sendable {
    /// One answer per destination, in the same order. Called with a position rounded to about a metre.
    func walks(from position: LatLon, to destinations: [LatLon]) async -> [Walking.Answer]
}

/// Walking times from Apple's own directions (MapKit's `MKDirections`, walking): the walking
/// route to each pharmacy, all of them asked at once. Each answer gives the time and the
/// distance, and the line of the way, which the map draws for the pharmacy the route goes to
/// (`RouteLine`): so drawing it asks Apple for nothing more.
///
/// This is the one request of the app that carries the position, and it goes to Apple and to
/// nobody else: there is no server of ours (README.md, "What the phone sends"). The position is
/// rounded to about a metre first, as the web rounds it.
struct AppleWalking: WalkingSource {
    func walks(from position: LatLon, to destinations: [LatLon]) async -> [Walking.Answer] {
        await withTaskGroup(of: (Int, Walking.Answer).self) { group in
            for (index, destination) in destinations.enumerated() {
                group.addTask { (index, await Self.walk(from: position, to: destination)) }
            }
            var answers = Array(repeating: Walking.Answer.unknown, count: destinations.count)
            for await (index, answer) in group { answers[index] = answer }
            return answers
        }
    }

    private static func walk(from: LatLon, to: LatLon) async -> Walking.Answer {
        let request = MKDirections.Request()
        request.source = item(at: from)
        request.destination = item(at: to)
        request.transportType = .walking
        let directions = Directions(MKDirections(request: request))
        do {
            let response = try await withTaskCancellationHandler {
                try await directions.value.calculate()
            } onCancel: {
                directions.value.cancel()
            }
            guard let route = response.routes.first else { return .noRoute }
            return .walk(Walk(meters: route.distance, seconds: route.expectedTravelTime, path: points(of: route.polyline)))
        } catch let error as MKError where error.code == .directionsNotFound {
            return .noRoute
        } catch {
            #if DEBUG
            log.debug("walking: no answer, \(String(describing: error), privacy: .public)")
            #endif
            return .unknown
        }
    }

    private static func points(of line: MKPolyline) -> [LatLon] {
        var coordinates = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: line.pointCount)
        line.getCoordinates(&coordinates, range: NSRange(location: 0, length: line.pointCount))
        return coordinates.filter(CLLocationCoordinate2DIsValid).map { LatLon(lat: $0.latitude, lon: $0.longitude) }
    }

    private static func item(at point: LatLon) -> MKMapItem {
        if #available(iOS 26, *) {
            MKMapItem(location: CLLocation(latitude: point.lat, longitude: point.lon), address: nil)
        } else {
            MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon)))
        }
    }

    #if DEBUG
    private static let log = Logger(subsystem: "io.github.tilapit.auki", category: "walking")
    #endif

    /// `MKDirections` is not marked as safe to share, and its `cancel()` is: the box lets the
    /// cancellation handler reach it.
    private final class Directions: @unchecked Sendable {
        let value: MKDirections
        init(_ value: MKDirections) { self.value = value }
    }
}
