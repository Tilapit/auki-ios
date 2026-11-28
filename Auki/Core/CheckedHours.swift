import Foundation

/// Old hours, said plainly: the web's `checkedLongAgo` (`lib/status.ts`, in the web's pull
/// request #47 of 28 Nov 2026, at c9346f4). Where a pharmacy's hours were last checked more
/// than a year ago, the card and its sheet say so in one line next to the status, with the
/// call one tap away. The status, the order and ehditkö are as they were.
///
/// It reads only what the tiles carry: `checkDate`, OpenStreetMap's `check_date:opening_hours`,
/// else `check_date`.
enum CheckedHours {
    /// How long a check of the hours holds before the card and the sheet say when it was made.
    static let holdsYears = 1

    /// True when the hours were last checked more than a year before `today`, and the status
    /// shown rests on them. `today` is the pharmacy's own date at the moment of the status,
    /// "YYYY-MM-DD", never the wall clock. A check exactly a year ago still holds; a day more
    /// and the line shows.
    ///
    /// No check date, or one that is no date: false, so the line stands only where a date says
    /// the hours are old, not wherever a mapper left none. Hours that are missing, unreadable or
    /// uncertain: false, their status already says so. Out-of-date data: false, nothing is read
    /// from it.
    static func longAgo(checkDate: String?, status: HoursStatus, today: String) -> Bool {
        guard let checkDate, restsOnHours(status), let checked = dayNumber(checkDate), let now = dayNumber(today) else { return false }
        return checked + holdsYears * 10_000 < now
    }

    /// The statuses read from hours: the ones an old check can make wrong.
    static func restsOnHours(_ status: HoursStatus) -> Bool {
        switch status {
        case .open, .soon, .open24, .closed: true
        case .missing, .unparseable, .uncertain, .stale: false
        }
    }

    /// "YYYY-MM-DD" as one number, 20240604, or nil when it is no date of the calendar. The years
    /// before 100 are none, as the web's reading has it.
    static func dayNumber(_ iso: String) -> Int? {
        guard iso.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil else { return nil }
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let (year, month, day) = (parts[0], parts[1], parts[2])
        guard year >= 100, (1...12).contains(month), day >= 1, day <= days(in: month, of: year) else { return nil }
        return year * 10_000 + month * 100 + day
    }

    private static func days(in month: Int, of year: Int) -> Int {
        switch month {
        case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }
}
