import Foundation
import Testing
@testable import Auki

/// The first window's sky: what the web's `computeSky` gives for the same instants and time zones.
struct SkyTests {
    struct Case: Sendable {
        var at: Double
        var zone: String
        var altitude: Double
        var look: Sky.Look
        var windows: Int
        var stops: [UInt32]
        var far: UInt32
        var near: UInt32
        var lit: [UInt32]
        var off: UInt32
        var glow: Double
    }

    static let cases = [
        // A December day and a midsummer noon in Helsinki, a November evening, a spring evening in Berlin, before sunrise
        // in Lisbon, the small hours in Athens; and a time zone the table doesn't have, which is Helsinki's sky with its own clock.
        Case(at: 1796125260, zone: "Europe/Helsinki", altitude: 5.88, look: .golden, windows: 2,
             stops: [0x194181, 0x2859A8, 0x396EBB, 0xB8BFD5, 0xE7D9CE, 0xF4D0B6], far: 0x7B94C0, near: 0x152948,
             lit: [0xB8B4B1, 0xB8B4B1, 0x21375E], off: 0x21375E, glow: 0.65),
        Case(at: 1782037200, zone: "Europe/Helsinki", altitude: 53.26, look: .day, windows: 2,
             stops: [0x1B4F9E, 0x2560B4, 0x2F6FC4, 0x86B7EA, 0xCFE4F7, 0xEDF5FB], far: 0x8FA9D2, near: 0x1C3357,
             lit: [0x5C7BA8, 0x5C7BA8, 0x2A4470], off: 0x2A4470, glow: 0.5),
        Case(at: 1795113660, zone: "Europe/Helsinki", altitude: -35.78, look: .night, windows: 3,
             stops: [0x040B1C, 0x081530, 0x0D2147, 0x132D5C, 0x1A3A70, 0x22477F], far: 0x14294F, near: 0x071223,
             lit: [0xF6D4BD, 0xF6D4BD, 0xF6D4BD], off: 0x0C1A31, glow: 1),
        Case(at: 1774024800, zone: "Europe/Berlin", altitude: 5.16, look: .golden, windows: 3,
             stops: [0x183F7E, 0x2858A6, 0x3A6EBA, 0xBEC0D3, 0xEAD8C9, 0xF5CCAE], far: 0x7891BD, near: 0x142747,
             lit: [0xC3BBB2, 0xC3BBB2, 0xC3BBB2], off: 0x20365B, glow: 0.67),
        Case(at: 1788239400, zone: "Europe/Lisbon", altitude: -11.25, look: .night, windows: 2,
             stops: [0x050E21, 0x0A1937, 0x102750, 0x1E3A6A, 0x2D4B7D, 0x365485], far: 0x182E56, near: 0x071324,
             lit: [0xF6D4BD, 0xF6D4BD, 0x0D1B32], off: 0x0D1B32, glow: 1),
        Case(at: 1768437900, zone: "Europe/Athens", altitude: -57.23, look: .night, windows: 1,
             stops: [0x040B1C, 0x081530, 0x0D2147, 0x132D5C, 0x1A3A70, 0x22477F], far: 0x14294F, near: 0x071223,
             lit: [0xF6D4BD, 0x0C1A31, 0x0C1A31], off: 0x0C1A31, glow: 1),
        Case(at: 1796130900, zone: "America/New_York", altitude: -0.27, look: .golden, windows: 2,
             stops: [0x143164, 0x254D94, 0x3967AF, 0xBBC0D6, 0xEFDDCD, 0xF8C39D], far: 0x5C77A9, near: 0x0E1F3A,
             lit: [0xF4D7B9, 0xF4D7B9, 0x182A4A], off: 0x182A4A, glow: 0.84),
    ]

    @Test(arguments: cases)
    func theSkyIsTheWebs(_ expected: Case) {
        let sky = Sky(at: expected.at, zone: expected.zone)
        #expect(sky.altitude == expected.altitude)
        #expect(sky.look == expected.look)
        #expect(sky.windows == expected.windows)
        #expect(sky.stops == expected.stops)
        #expect(sky.far == expected.far)
        #expect(sky.near == expected.near)
        #expect(sky.lit == expected.lit)
        #expect(sky.off == expected.off)
        #expect(sky.glow == expected.glow)
    }

    @Test func whiteTextIsReadOnItsUpperHalfAtEveryHour() {
        func luminance(_ color: UInt32) -> Double {
            func channel(_ shift: UInt32) -> Double {
                let value = Double((color >> shift) & 0xFF) / 255
                return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
        }
        // Every ten minutes of a midsummer day and of a midwinter one.
        for start in [1_782_000_000.0, 1_797_724_800.0] {
            for step in 0..<144 {
                let sky = Sky(at: start + Double(step) * 600, zone: "Europe/Helsinki")
                for stop in sky.stops.prefix(3) {
                    #expect(1.05 / (luminance(stop) + 0.05) >= 4.5, "\(sky.altitude)")
                }
            }
        }
    }
}
