import Foundation
import Testing
@testable import Auki

/// Swedish, the app's third language (2 Dec 2026): the web's wording (`lib/i18n/sv.ts`) and
/// the web's forms for times, dates and numbers (`lib/format.ts`, sv-FI). Each expected line
/// is the one the web's own tests expect, or the web's string as it stands.
struct SwedishTests {
    let sv = Texts(.sv)
    let nbsp = Format.nbsp

    @Test func thePhonesLanguagePicksIt() {
        // iOS chooses among the bundle's languages by the phone's own list: the app only reads the answer.
        #expect(Language(rawValue: "sv") == .sv)
        #expect(Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: ["sv-FI", "fi-FI"]).first == "sv")
        #expect(Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: ["sv-SE"]).first == "sv")
        #expect(Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: ["fi-FI", "sv-FI"]).first == "fi")
    }

    @Test func timesDatesAndNumbersAsFinlandWritesThem() {
        let format = Format(language: .sv)
        #expect(format.clock("20:44") == "20.44")
        #expect(format.clock("24:00") == "24.00")
        #expect(format.clockShort("20:45") == "kl.\(nbsp)20.45")
        #expect(format.clockShort("21:00") == "kl.\(nbsp)21")
        #expect(format.distance(220) == "220\(nbsp)m")
        #expect(format.distance(1120) == "1,1\(nbsp)km")
        #expect(format.minutes(3) == "3\(nbsp)min")
        #expect(format.minutes(3, spoken: true) == "3\(nbsp)minuter")
        #expect(format.minutes(1, spoken: true) == "1\(nbsp)minut")
        #expect(format.date("2023-09-13") == "13.9.2023")
        #expect(format.inMonth("2024-06-02") == "juni\(nbsp)2024")
        // A Swedish date has no full stop of its own: the sentence around it ends with one.
        let noon = 1_795_341_600 // 22 Nov 2026, 12:00 in Helsinki
        #expect(format.day(of: noon, zone: "Europe/Helsinki") == "22.11")
        #expect(sv.fetched(noon).hasSuffix("."))
        #expect(!sv.fetched(noon).hasSuffix(".."))
    }

    @Test func theFirstWindowAndTheSearchInTheWebsWords() {
        #expect(sv.headline == "Hitta närmaste öppna apotek")
        #expect(sv.locate == "Visa apotek nära mig")
        #expect(sv.searchPlace == "Sök med platsens namn")
        #expect(sv.placePlaceholder == "T.ex. Kampen eller Riga")
        #expect(sv.lookupNote(.notFound("Qwxzvyy"))?.title == "Platsen ”Qwxzvyy” hittades inte")
        #expect(sv.title(of: .denied) == "Positionen är blockerad för den här appen")
        #expect(sv.title(of: .notCovered) == "\(Brand.name) omfattar inte det här landet ännu")
        #expect(sv.project == "Ett projekt för en jobbansökan av Janne Lappi. Inte en tjänst från Treat Health.")
    }

    @Test func theStatusLinesInTheWebsWords() {
        let zone = "Europe/Helsinki"
        let now = 1_795_341_600
        func status(_ status: HoursStatus) -> String { sv.status(status, zone: zone, now: now, deviceZone: zone) }
        #expect(status(.open(closes: now + 9 * 3600)) == "Öppet till kl.\(nbsp)21")
        #expect(status(.soon(closes: now + 45 * 60)) == "Stänger snart, kl.\(nbsp)12.45")
        #expect(status(.closed(opens: now + 21 * 3600)) == "Stängt, öppnar i morgon kl.\(nbsp)9")
        #expect(status(.closed(opens: nil)) == "Stängt")
        #expect(status(.open24) == "Öppet dygnet runt")
        #expect(status(.missing) == "Öppettiderna är inte angivna")
        #expect(status(.unparseable(raw: "ring och fråga")) == "Öppettiderna är oklara: ”ring och fråga”")
        #expect(sv.checked("2024-06-02") == "Öppettiderna kontrollerades i juni\(nbsp)2024.")
    }

    @Test func theCardAndTheWeekInTheWebsWords() {
        #expect(sv.openNow(0) == "Inget apotek i närheten är öppet")
        #expect(sv.openNow(1) == "Ett apotek öppet just nu")
        #expect(sv.openNow(2) == "2 apotek öppna just nu")
        #expect(sv.pharmacyCount(1) == "1 apotek")
        #expect(sv.slack(16) == "16\(nbsp)min till godo")
        #expect(sv.tooLateDetail(closes: "kl.\(nbsp)21", arrive: "21.01") == "Stänger kl.\(nbsp)21, du skulle vara framme 21.01.")
        #expect(sv.timelineSpoken(arrive: "20.44", closes: "21.00", slackMin: 16) == "Framme 20.44. Stänger 21.00. 16\(nbsp)minuter till godo.")
        #expect(sv.route == "Rutt" && sv.call == "Ring" && sv.showAtCounter == "Visa på apoteket")
        #expect(sv.routeLabel("Kampin apteekki", walking: true) == "Rutt till fots: Kampin apteekki")
        #expect(sv.closerClosed(1) == "Det närmare apoteket är stängt.")
        #expect(sv.closerClosed(3) == "De 3 närmare apoteken är stängda.")
        #expect(sv.daysLabel([0, 1, 2, 3, 4]) == "Må–fr")
        #expect(sv.daysLabel([5]) == "Lö")
        #expect(sv.daysLabel([3, 6]) == "To, sö")
        #expect(sv.daysLabel([0, 1, 2, 3, 4, 5, 6]) == "Varje dag")
        #expect(sv.dayHours(.closed) == "stängt")
    }

    @Test func noLineBreaksTheCopyRules() {
        // No exclamation marks, no em dashes, and the quotation marks Finnish has.
        let lines = [
            sv.headline, sv.locate, sv.searchPlace, sv.bannerAsk, sv.bannerPharmacist, sv.handOff, sv.privacy, sv.project,
            sv.counterTitle, sv.counterIfNotFound, sv.counterIfRefused, sv.staleBody(fetched: 0), sv.lookupNote(.notFound("x"))?.title ?? "",
            sv.body(of: .offline) ?? "", sv.body(of: .failed) ?? "", sv.title(of: .none),
        ]
        for line in lines {
            #expect(!line.isEmpty)
            #expect(!line.contains("!") && !line.contains("—") && !line.contains("\"") && !line.contains("“"), "\(line)")
        }
    }

    @Test func townsHaveTheirSwedishNamesAsOnTheWeb() {
        #expect(TownNames.name("Helsinki", in: .sv) == "Helsingfors")
        #expect(TownNames.name("Turku", in: .sv) == "Åbo")
        #expect(TownNames.name("Tampere", in: .sv) == "Tammerfors")
        #expect(TownNames.name("København K", in: .sv) == "Köpenhamn")
        #expect(TownNames.name("Rīga", in: .sv) == "Riga")
        #expect(TownNames.name("Praha", in: .sv) == "Prag")
        // The other two languages keep Finland's towns as OpenStreetMap writes them.
        #expect(TownNames.name("Helsinki", in: .fi) == "Helsinki")
        #expect(TownNames.name("Turku", in: .en) == "Turku")
        #expect(TownNames.name("Berlin", in: .sv) == "Berlin")
    }

    @Test func theGuidanceAndTheDetailsHaveTheWebsSwedish() throws {
        let guidance = try #require(Guidance.bundled)
        let guide = try #require(guidance.guide(home: "FI", here: "EE"))
        #expect(guide.ePrescription.text(.sv) == "Ett elektroniskt recept som skrivits i Finland kan användas i Estland.")
        #expect(guide.field?.callAsFunction(.sv).hasPrefix("Prövat i Tallinn 11/2026") == true)
        #expect(guide.inLanguage(.sv) == "på estniska")
        // The counter card stays in the pharmacy's language, whatever the app's.
        #expect(guide.card?.lang == "et")
        let swedish = guidance.homesInOrder(.sv).map(\.code)
        #expect(swedish.count == guidance.homes.count)
        #expect(Set(swedish) == Set(guidance.homesInOrder(.fi).map(\.code)))
        #expect(guidance.homeEntry("FI")?.name(.sv) == "Finland")
        for home in guidance.homes { #expect(!home.name(.sv).isEmpty && !home.inCountry(.sv).isEmpty) }
        for place in guidance.here { #expect(!place.inCountry(.sv).isEmpty && !place.inLanguage(.sv).isEmpty) }
    }
}
