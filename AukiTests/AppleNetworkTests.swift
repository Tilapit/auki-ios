import Foundation
import Testing
@testable import Auki

/// Against Apple itself, on demand and never in CI: these ask Apple's search and Apple's
/// directions over the network, and Apple answers an app about fifty times a minute.
///
///     TEST_RUNNER_AUKI_NETWORK=1 xcodebuild test -project Auki.xcodeproj -scheme Auki \
///       -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AukiTests/AppleNetworkTests
///
/// Without `AUKI_NETWORK` they are skipped (`README.md`, "Tests"). They take about two minutes:
/// the searches are paced, one every second and a half.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["AUKI_NETWORK"] == "1", "Asks Apple over the network: set TEST_RUNNER_AUKI_NETWORK=1"), .serialized)
struct AppleNetworkTests {
    /// The capital of each of the 31 countries the app covers (the web's `data/countries/here.ts`),
    /// by the names a user would type: in English, in Finnish, and as the city calls itself. The
    /// positions are the web's `lib/firstCity.ts`; Bern's, which that list doesn't have, is its own.
    static let capitals: [(country: String, names: [String], at: LatLon)] = [
        ("FI", ["Helsinki", "Helsingfors"], LatLon(lat: 60.1699, lon: 24.9384)),
        ("EE", ["Tallinn", "Tallinna"], LatLon(lat: 59.437, lon: 24.7536)),
        ("LV", ["Riga", "Riika", "Rīga"], LatLon(lat: 56.9496, lon: 24.1052)),
        ("LT", ["Vilnius", "Vilna"], LatLon(lat: 54.6872, lon: 25.2797)),
        ("PL", ["Warsaw", "Varsova", "Warszawa"], LatLon(lat: 52.2297, lon: 21.0122)),
        ("CZ", ["Prague", "Praha"], LatLon(lat: 50.0875, lon: 14.4213)),
        ("HR", ["Zagreb"], LatLon(lat: 45.815, lon: 15.9819)),
        ("PT", ["Lisbon", "Lissabon", "Lisboa"], LatLon(lat: 38.7223, lon: -9.1393)),
        ("ES", ["Madrid"], LatLon(lat: 40.4168, lon: -3.7038)),
        ("DE", ["Berlin", "Berliini"], LatLon(lat: 52.52, lon: 13.405)),
        ("AT", ["Vienna", "Wien"], LatLon(lat: 48.2082, lon: 16.3738)),
        ("CH", ["Bern", "Berne"], LatLon(lat: 46.948, lon: 7.4474)),
        ("DK", ["Copenhagen", "Kööpenhamina", "København"], LatLon(lat: 55.6761, lon: 12.5683)),
        ("NO", ["Oslo"], LatLon(lat: 59.9139, lon: 10.7522)),
        ("SE", ["Stockholm", "Tukholma"], LatLon(lat: 59.3326, lon: 18.0649)),
        ("GR", ["Athens", "Ateena", "Αθήνα"], LatLon(lat: 37.9838, lon: 23.7275)),
        ("HU", ["Budapest"], LatLon(lat: 47.4979, lon: 19.0402)),
        ("IT", ["Rome", "Rooma", "Roma"], LatLon(lat: 41.9028, lon: 12.4964)),
        ("MT", ["Valletta"], LatLon(lat: 35.8989, lon: 14.5146)),
        ("SI", ["Ljubljana"], LatLon(lat: 46.0569, lon: 14.5058)),
        ("SK", ["Bratislava"], LatLon(lat: 48.1486, lon: 17.1077)),
        ("BE", ["Brussels", "Bryssel", "Bruxelles", "Brussel"], LatLon(lat: 50.8503, lon: 4.3517)),
        ("BG", ["Sofia", "София"], LatLon(lat: 42.6977, lon: 23.3219)),
        ("CY", ["Nicosia", "Nikosia", "Λευκωσία"], LatLon(lat: 35.1856, lon: 33.3823)),
        ("FR", ["Paris", "Pariisi"], LatLon(lat: 48.8566, lon: 2.3522)),
        ("IE", ["Dublin"], LatLon(lat: 53.3498, lon: -6.2603)),
        ("LU", ["Luxembourg", "Luxemburg"], LatLon(lat: 49.6116, lon: 6.1319)),
        ("NL", ["Amsterdam"], LatLon(lat: 52.3676, lon: 4.9041)),
        ("RO", ["Bucharest", "Bukarest", "București"], LatLon(lat: 44.4268, lon: 26.1025)),
        ("IS", ["Reykjavik", "Reykjavík"], LatLon(lat: 64.1466, lon: -21.9426)),
        ("LI", ["Vaduz"], LatLon(lat: 47.141, lon: 9.5209)),
    ]

    @Test func theListIsTheCountriesTheAppCovers() throws {
        let covered = try #require(Guidance.bundled).here.map(\.code).sorted()
        #expect(Self.capitals.map(\.country).sorted() == covered)
        #expect(Self.capitals.count == 31)
    }

    /// Each capital, by each of its names, gets a place, and the place is the capital: within
    /// 30 km of it. One search every second and a half, so Apple's limit is not met.
    @Test(.timeLimit(.minutes(5))) func theCapitalOfEveryCoveredCountryIsFoundByItsNames() async {
        let finder = PlaceFinder()
        var searched = 0
        for capital in Self.capitals {
            for name in capital.names {
                if searched > 0 { try? await Task.sleep(for: .seconds(1.5)) }
                searched += 1
                let started = ContinuousClock.now
                let answer = await Deadline.value(within: Config.placeSearchSeconds) { await finder.place(named: name) }
                let took = started.duration(to: .now)
                let ms = took.components.seconds * 1000 + took.components.attoseconds / 1_000_000_000_000_000
                guard case .found(let place) = answer else {
                    Issue.record("\(capital.country) \(name): \(answer.map { "\($0)" } ?? "no answer in \(Config.placeSearchSeconds) s")")
                    print("CAPITAL \(capital.country) \(name): \(answer.map { "\($0)" } ?? "no answer") after \(ms) ms")
                    continue
                }
                let km = Geo.distanceMeters(place.position, capital.at) / 1000
                print("CAPITAL \(capital.country) \(name): \(place.name), \(String(format: "%.1f", km)) km from the capital, after \(ms) ms")
                #expect(km < 30, "\(capital.country) \(name): found \(place.name), \(Int(km)) km from the capital")
            }
        }
        print("CAPITAL searched \(searched) names of \(Self.capitals.count) capitals")
    }

    /// Apple's directions, called off while they are on their way, never answer by themselves
    /// (30 Nov 2026): the walking source answers for them, at once.
    @Test(.timeLimit(.minutes(1))) func walkingTimesThatAreCalledOffOnTheirWayAnswerAtOnce() async {
        let stockholm = LatLon(lat: 59.3326, lon: 18.0649)
        for (index, delay) in [0.03, 0.1].enumerated() {
            let destinations = (0..<3).map { LatLon(lat: 59.34 + Double($0 + index * 3) * 0.002, lon: 18.05) }
            let started = ContinuousClock.now
            let asking = Task { await AppleWalking().walks(from: stockholm, to: destinations) }
            try? await Task.sleep(for: .seconds(delay))
            asking.cancel()
            // Not `await asking.value`: before the change that never returned.
            let answers = await Deadline.value(within: 10) { await asking.value }
            print("CAPITAL directions called off after \(delay) s: \(answers.map { "\($0.count) answers" } ?? "never answered"), \(started.duration(to: .now))")
            #expect(answers?.count == 3, "Called off after \(delay) s, the walking source still answers for every destination")
            #expect(started.duration(to: .now) < .seconds(3))
        }
    }
}
