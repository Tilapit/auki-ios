import Foundation

/// The three languages of the app: Finnish first, then Swedish and English (the web's CLAUDE.md, "Content rules").
enum Language: String, Sendable {
    case fi, sv, en

    /// The one iOS picked for the app from the three it offers, by the phone's languages. Anything else reads Finnish.
    static var current: Language {
        Bundle.main.preferredLocalizations.first.flatMap(Language.init(rawValue:)) ?? .fi
    }
}

/// Numbers, times and distances as the copy rules write them: the web's `lib/format.ts`.
/// Finnish: "klo 20.45", "klo 21", "1,1 km", a non-breaking space between a number and its
/// unit. Swedish as it is written in Finland: the same with "kl." for "klo", and a date without
/// a full stop of its own ("22.11"). English: en-GB, 24-hour times, "1.1 km".
struct Format: Sendable {
    let language: Language

    static let nbsp = "\u{00A0}"

    /// A full clock time, from "HH:mm": "20.44" / "20:44". A closing at midnight is "24.00" / "24:00".
    func clock(_ wall: String) -> String {
        let (hour, minute) = Self.parts(wall)
        switch language {
        case .fi, .sv: return "\(hour).\(Self.two(minute))"
        case .en: return "\(Self.two(hour)):\(Self.two(minute))"
        }
    }

    /// A time for status lines: "klo 21", "klo 20.45" / "21:00", "midnight".
    func clockShort(_ wall: String) -> String {
        let (hour, minute) = Self.parts(wall)
        switch language {
        case .fi: return minute == 0 ? "klo\(Self.nbsp)\(hour)" : "klo\(Self.nbsp)\(clock(wall))"
        case .sv: return minute == 0 ? "kl.\(Self.nbsp)\(hour)" : "kl.\(Self.nbsp)\(clock(wall))"
        case .en: return wall == "24:00" ? "midnight" : clock(wall)
        }
    }

    /// 0 to 994 m to the nearest 10 m, from there on kilometres with one decimal: "220 m", "1,1 km" / "1.1 km".
    func distance(_ meters: Double) -> String {
        guard meters.isFinite, meters >= 0, meters < 1e9 else { return "" }
        let rounded = Int((meters / 10).rounded()) * 10
        if rounded < 1000 { return "\(rounded)\(Self.nbsp)m" }
        let tenths = Int((Double(rounded) / 100).rounded())
        let separator = language == .en ? "." : ","
        return "\(tenths / 10)\(separator)\(tenths % 10)\(Self.nbsp)km"
    }

    /// Whole minutes: "3 min" in every language. Spoken, for text that is only read aloud, in
    /// full words: "3 minuuttia", "1 minuutti" / "3 minuter", "1 minut" / "3 minutes", "1 minute".
    func minutes(_ value: Int, spoken: Bool = false) -> String {
        guard spoken else { return "\(value)\(Self.nbsp)min" }
        switch language {
        case .fi: return "\(value)\(Self.nbsp)\(value == 1 ? "minuutti" : "minuuttia")"
        case .sv: return "\(value)\(Self.nbsp)\(value == 1 ? "minut" : "minuter")"
        case .en: return "\(value)\(Self.nbsp)\(value == 1 ? "minute" : "minutes")"
        }
    }

    /// The day an instant falls on, on the device's clock: "22.11." / "22.11" / "22 Nov".
    func day(of instant: Int, zone: String = TimeZone.current.identifier) -> String {
        let wall = Zone.wall(at: instant, zone: zone)
        switch language {
        case .fi: return "\(wall.day).\(wall.month)."
        case .sv: return "\(wall.day).\(wall.month)"
        case .en: return "\(wall.day)\(Self.nbsp)\(Self.months[wall.month - 1])"
        }
    }

    /// A calendar date, from "YYYY-MM-DD": "13.9.2023" / "13 Sept 2023". Anything else is given back as it came.
    func date(_ iso: String) -> String {
        let pieces = iso.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3, (1...12).contains(pieces[1]), (1...31).contains(pieces[2]) else { return iso }
        switch language {
        case .fi, .sv: return "\(pieces[2]).\(pieces[1]).\(pieces[0])"
        case .en: return "\(pieces[2]) \(Self.months[pieces[1] - 1]) \(pieces[0])"
        }
    }

    /// The month of a date, "YYYY-MM-DD", as a sentence says when something was done in it:
    /// "kesäkuussa 2024" / "juni 2024" / "June 2024". Finnish puts the "in" into the word (every month's name
    /// ends in "kuu", which takes "-ssa"); the Swedish and the English sentence have their own. The year never
    /// parts from its month at a line break. Anything else is given back as it came.
    func inMonth(_ iso: String) -> String {
        let pieces = iso.split(separator: "-").compactMap { Int($0) }
        guard pieces.count >= 2, (1...12).contains(pieces[1]) else { return iso }
        switch language {
        case .fi: return "\(Self.finnishMonths[pieces[1] - 1])ssa\(Self.nbsp)\(pieces[0])"
        case .sv: return "\(Self.swedishMonths[pieces[1] - 1])\(Self.nbsp)\(pieces[0])"
        case .en: return "\(Self.longMonths[pieces[1] - 1])\(Self.nbsp)\(pieces[0])"
        }
    }

    /// The time of an instant on the device's clock, as a status line says it: "klo 20.41" / "kl. 20.41" / "20:41".
    func time(of instant: Int, zone: String = TimeZone.current.identifier) -> String {
        clockShort(Zone.clock(instant, zone: zone))
    }

    private static let finnishMonths = ["tammikuu", "helmikuu", "maaliskuu", "huhtikuu", "toukokuu", "kesäkuu", "heinäkuu", "elokuu", "syyskuu", "lokakuu", "marraskuu", "joulukuu"]
    private static let swedishMonths = ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober", "november", "december"]
    private static let longMonths = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    // en-GB's short month names.
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sept", "Oct", "Nov", "Dec"]

    private static func parts(_ wall: String) -> (hour: Int, minute: Int) {
        let pieces = wall.split(separator: ":").map { Int($0) ?? 0 }
        return (pieces.first ?? 0, pieces.count > 1 ? pieces[1] : 0)
    }

    private static func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
}
