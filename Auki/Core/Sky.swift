import Foundation

/// The first window's sky follows the sun, not the clock: the web's `lib/sky.ts`.
///
/// Where the sun stands comes from the device's time zone (a small table of European zones,
/// Helsinki otherwise): no position is asked for and nothing is fetched. The windows of the
/// skyline follow the local clock. The pharmacy's cross is always lit and is no part of this.
struct Sky: Equatable, Sendable {
    enum Look: String, Sendable {
        case night, twilight, golden, day
    }

    /// The sun's altitude in degrees; negative below the horizon.
    var altitude: Double
    /// The nearest of the four looks. The colours themselves are blended.
    var look: Look
    /// 1 few windows lit (after midnight), 2 some (morning, daytime, late evening), 3 many (evening).
    var windows: Int
    /// Six stops from the top to the horizon, as 0xRRGGBB.
    var stops: [UInt32]
    var far: UInt32
    var near: UInt32
    /// The windows' groups: lit all night, from morning to late evening, in the evening; and never.
    var lit: [UInt32]
    var off: UInt32
    /// How strongly the pharmacy's sign glows on the street.
    var glow: Double

    /// Latitude and longitude of a representative city of each time zone.
    private static let zones: [String: (Double, Double)] = [
        "Europe/Helsinki": (60.17, 24.94), "Europe/Mariehamn": (60.1, 19.94), "Europe/Tallinn": (59.44, 24.75), "Europe/Riga": (56.95, 24.11),
        "Europe/Vilnius": (54.69, 25.28), "Europe/Stockholm": (59.33, 18.07), "Europe/Oslo": (59.91, 10.75), "Europe/Copenhagen": (55.68, 12.57),
        "Atlantic/Reykjavik": (64.15, -21.94), "Europe/Warsaw": (52.23, 21.01), "Europe/Prague": (50.08, 14.44), "Europe/Bratislava": (48.15, 17.11),
        "Europe/Budapest": (47.5, 19.04), "Europe/Vienna": (48.21, 16.37), "Europe/Berlin": (52.52, 13.4), "Europe/Zurich": (47.37, 8.54),
        "Europe/Vaduz": (47.14, 9.52), "Europe/Amsterdam": (52.37, 4.9), "Europe/Brussels": (50.85, 4.35), "Europe/Luxembourg": (49.61, 6.13),
        "Europe/Paris": (48.86, 2.35), "Europe/London": (51.51, -0.13), "Europe/Dublin": (53.35, -6.26), "Europe/Madrid": (40.42, -3.7),
        "Europe/Lisbon": (38.72, -9.14), "Atlantic/Canary": (28.12, -15.43), "Europe/Rome": (41.9, 12.5), "Europe/Malta": (35.9, 14.51),
        "Europe/Ljubljana": (46.06, 14.51), "Europe/Zagreb": (45.81, 15.98), "Europe/Belgrade": (44.79, 20.45), "Europe/Athens": (37.98, 23.73),
        "Asia/Nicosia": (35.19, 33.38), "Europe/Nicosia": (35.19, 33.38), "Europe/Sofia": (42.7, 23.32), "Europe/Bucharest": (44.43, 26.1),
        "Europe/Kyiv": (50.45, 30.52), "Europe/Kiev": (50.45, 30.52), "Europe/Istanbul": (41.01, 28.98),
    ]

    private struct Scheme {
        var look: Look
        /// The sun's altitude where this look is at full strength.
        var at: Double
        /// The first three stops sit behind white text, and each keeps at least 4.5:1 against it; blends of two such colours do too.
        var stops: [UInt32]
        var far: UInt32
        var near: UInt32
        var on: UInt32
        var off: UInt32
        var glow: Double
    }

    private static let schemes = [
        Scheme(look: .night, at: -12, stops: [0x040B1C, 0x081530, 0x0D2147, 0x132D5C, 0x1A3A70, 0x22477F], far: 0x14294F, near: 0x071223, on: 0xF6D4BD, off: 0x0C1A31, glow: 1),
        Scheme(look: .twilight, at: -4, stops: [0x0E2652, 0x1E417F, 0x2F5CA6, 0x8BBAEC, 0xE3EEF6, 0xF6D4BD], far: 0x3E5F96, near: 0x0B1B31, on: 0xF6D4BD, off: 0x12233D, glow: 1),
        Scheme(look: .golden, at: 2, stops: [0x17386F, 0x2A55A0, 0x3F6DB5, 0xD8C4C8, 0xF6D2B4, 0xF9B98A], far: 0x6E86B4, near: 0x10223F, on: 0xF3D9B6, off: 0x1B2F52, glow: 0.75),
        Scheme(look: .day, at: 12, stops: [0x1B4F9E, 0x2560B4, 0x2F6FC4, 0x86B7EA, 0xCFE4F7, 0xEDF5FB], far: 0x8FA9D2, near: 0x1C3357, on: 0x5C7BA8, off: 0x2A4470, glow: 0.5),
    ]

    /// The sky at an instant, in epoch seconds, over a time zone.
    init(at instant: Double, zone: String) {
        let position = Self.zones[zone] ?? Self.zones["Europe/Helsinki"]!
        let altitude = Self.altitude(at: instant, latitude: position.0, longitude: position.1)

        // The two looks on either side of the sun's altitude, blended.
        let all = Self.schemes
        var lower = all[0], upper = all[all.count - 1], mix = 0.0
        if altitude <= lower.at {
            upper = lower
        } else if altitude >= upper.at {
            lower = upper
        } else if let index = all.indices.dropLast().first(where: { altitude >= all[$0].at && altitude < all[$0 + 1].at }) {
            lower = all[index]
            upper = all[index + 1]
            mix = (altitude - lower.at) / (upper.at - lower.at)
        }
        func blend(_ a: UInt32, _ b: UInt32) -> UInt32 {
            [16, 8, 0].reduce(0) { sum, shift in
                let from = Double((a >> shift) & 0xFF), to = Double((b >> shift) & 0xFF)
                return sum | UInt32((from + (to - from) * mix).rounded()) << shift
            }
        }

        let minutes = Self.minutes(at: instant, zone: zone, longitude: position.1)
        windows = 2
        if minutes >= 30, minutes < 330 { windows = 1 }
        if minutes >= 960, minutes < 1380 { windows = 3 }

        let on = blend(lower.on, upper.on)
        off = blend(lower.off, upper.off)
        lit = [on, windows >= 2 ? on : off, windows >= 3 ? on : off]
        stops = zip(lower.stops, upper.stops).map(blend)
        far = blend(lower.far, upper.far)
        near = blend(lower.near, upper.near)
        glow = ((lower.glow + (upper.glow - lower.glow) * mix) * 100).rounded() / 100
        self.altitude = (altitude * 100).rounded() / 100
        look = mix < 0.5 ? lower.look : upper.look
    }

    /// Low-precision solar position (Astronomical Almanac), good to about 0.1 degrees.
    private static func altitude(at instant: Double, latitude: Double, longitude: Double) -> Double {
        let rad = Double.pi / 180
        let days = instant / 86_400 - 10_957.5
        let meanLongitude = 280.46 + 0.9856474 * days
        let meanAnomaly = (357.528 + 0.9856003 * days) * rad
        let ecliptic = (meanLongitude + 1.915 * sin(meanAnomaly) + 0.02 * sin(2 * meanAnomaly)) * rad
        let obliquity = (23.439 - 0.0000004 * days) * rad
        let rightAscension = atan2(cos(obliquity) * sin(ecliptic), cos(ecliptic))
        let declination = asin(sin(obliquity) * sin(ecliptic))
        let siderealHours = 18.697374558 + 24.06570982441908 * days
        let hourAngle = (siderealHours * 15 + longitude) * rad - rightAscension
        let phi = latitude * rad
        return asin(sin(phi) * sin(declination) + cos(phi) * cos(declination) * cos(hourAngle)) / rad
    }

    /// Minutes past midnight on the zone's clock.
    private static func minutes(at instant: Double, zone: String, longitude: Double) -> Int {
        guard let timeZone = TimeZone(identifier: zone) else {
            let utc = Int(instant / 60) % 1440
            return (utc + Int((longitude * 4).rounded()) + 1440) % 1440
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: instant))
        return (parts.hour ?? 12) * 60 + (parts.minute ?? 0)
    }
}
