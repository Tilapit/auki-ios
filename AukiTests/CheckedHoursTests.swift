import Foundation
import Testing
@testable import Auki

/// Old hours, said plainly: the web's cases of `tests/unit/checked.test.ts` (its pull request
/// #47, at c9346f4), the same dates and the same answers.
struct CheckedHoursTests {
    let open = HoursStatus.open(closes: 0)
    let nbsp = Format.nbsp

    @Test func aCheckHoldsForExactlyAYearAndTheLineShowsFromTheDayAfter() {
        #expect(!CheckedHours.longAgo(checkDate: "2025-11-28", status: open, today: "2026-11-28"))
        #expect(CheckedHours.longAgo(checkDate: "2025-11-27", status: open, today: "2026-11-28"))
        #expect(CheckedHours.longAgo(checkDate: "2024-06-04", status: open, today: "2026-11-28"))
        #expect(!CheckedHours.longAgo(checkDate: "2026-03-12", status: open, today: "2026-11-28"))
    }

    @Test func theYearIsCountedAcrossALeapDay() {
        #expect(!CheckedHours.longAgo(checkDate: "2024-02-29", status: open, today: "2025-02-28"))
        #expect(CheckedHours.longAgo(checkDate: "2024-02-29", status: open, today: "2025-03-01"))
    }

    @Test func noLineWithoutACheckDateOrWithOneThatIsNoDate() {
        #expect(!CheckedHours.longAgo(checkDate: nil, status: open, today: "2026-11-28"))
        #expect(!CheckedHours.longAgo(checkDate: "", status: open, today: "2026-11-28"))
        for bad in ["2024-06", "2024", "2023-02-30", "2024-13-01", "04.06.2024", "yes", "0024-06-04", "2024-6-4"] {
            #expect(!CheckedHours.longAgo(checkDate: bad, status: open, today: "2026-11-28"), "\(bad)")
        }
    }

    @Test func noLineForACheckAfterTheDayOfTheStatus() {
        #expect(!CheckedHours.longAgo(checkDate: "2027-01-01", status: open, today: "2026-11-28"))
        #expect(!CheckedHours.longAgo(checkDate: "9999-12-31", status: open, today: "2026-11-28"))
    }

    @Test func theLineStandsOnEveryStatusReadFromHoursAndOnNoneOfTheOthers() {
        let read: [HoursStatus] = [open, .soon(closes: 0), .open24, .closed(opens: nil), .closed(opens: 1)]
        for status in read { #expect(CheckedHours.longAgo(checkDate: "2023-09-13", status: status, today: "2026-11-28"), "\(status)") }
        let unread: [HoursStatus] = [.missing, .unparseable(raw: "soita"), .uncertain(raw: "kesällä lyhyemmin"), .stale]
        for status in unread { #expect(!CheckedHours.longAgo(checkDate: "2023-09-13", status: status, today: "2026-11-28"), "\(status)") }
    }

    @Test func theMonthIsInTheInessiveInFinnishForEveryMonth() {
        let months = ["tammikuussa", "helmikuussa", "maaliskuussa", "huhtikuussa", "toukokuussa", "kesäkuussa", "heinäkuussa", "elokuussa", "syyskuussa", "lokakuussa", "marraskuussa", "joulukuussa"]
        for (index, month) in months.enumerated() {
            let iso = "2024-\(index < 9 ? "0" : "")\(index + 1)-15"
            #expect(Format(language: .fi).inMonth(iso) == "\(month)\(nbsp)2024")
        }
    }

    @Test func inEnglishTheMonthAndTheYearTheSentenceHasItsOwnIn() {
        let en = Format(language: .en)
        #expect(en.inMonth("2024-06-04") == "June\(nbsp)2024")
        #expect(en.inMonth("2023-09-13") == "September\(nbsp)2023")
        #expect(en.inMonth("2024-01-31") == "January\(nbsp)2024")
    }

    @Test func theLineInBothLanguages() {
        #expect(Texts(.fi).checked("2024-06-04") == "Aukioloajat tarkistettu kesäkuussa\(nbsp)2024.")
        #expect(Texts(.fi).checkedCall == "Varmista soittamalla.")
        #expect(Texts(.en).checked("2024-06-04") == "Hours last checked in June\(nbsp)2024.")
        #expect(Texts(.en).checkedCall == "Call to make sure.")
    }

    @Test func theDayIsTheMomentOfTheStatusOnThePharmacysCalendar() {
        // Monday 23 November 2026, 00:00 in Helsinki.
        let midnight = 1_795_384_800
        func row(_ checkDate: String) -> Row {
            let pharmacy = TilePharmacy(
                id: "n501", lat: 60.17, lon: 24.94, name: "Apteekki", street: nil, country: "FI", zone: "Europe/Helsinki",
                generated: midnight, windowFrom: midnight, windowUntil: midnight + 8 * 86_400,
                hours: .parsed(open: [Interval(from: midnight + 8 * 3600, to: midnight + 21 * 3600)], unknown: [], raw: nil),
                checkDate: checkDate
            )
            return Row(pharmacy: pharmacy, meters: 100, status: .open(closes: midnight + 21 * 3600))
        }
        // 20.41 on Monday in Helsinki: exactly a year.
        #expect(!row("2025-11-23").checkedLongAgo(at: midnight + 20 * 3600 + 41 * 60))
        // 00.10 on Tuesday in Helsinki, still Monday in UTC: a year and a day on the pharmacy's calendar.
        #expect(row("2025-11-23").checkedLongAgo(at: midnight + 24 * 3600 + 10 * 60))
        #expect(row("2024-06-04").checkedLongAgo(at: midnight + 12 * 3600))
    }
}
