import SwiftUI

/// Every string of the app, Finnish first, then English, side by side: the web's
/// `lib/i18n/fi.ts` and `en.ts` for the views this app has. The wording is the web's where
/// the web has the same line. Sentence case, plain verbs, no exclamation marks.
struct Texts: Sendable {
    let language: Language
    let format: Format

    init(_ language: Language) {
        self.language = language
        self.format = Format(language: language)
    }

    private func pick(_ fi: String, _ en: String) -> String { language == .fi ? fi : en }

    // MARK: The first window

    var headline: String { pick("Löydä lähin auki oleva apteekki", "Find the nearest open pharmacy") }
    var locate: String { pick("Näytä apteekit lähelläni", "Show pharmacies near me") }
    var locating: String { pick("Haetaan sijaintiasi…", "Finding your location…") }
    var searching: String { pick("Haetaan apteekkeja…", "Finding pharmacies…") }

    // MARK: The place search

    var searchPlace: String { pick("Hae paikan nimellä", "Search by place name") }
    var placeLabel: String { pick("Paikka", "Place") }
    var placePlaceholder: String { pick("Esim. Kamppi tai Riika", "E.g. Kamppi or Riga") }
    var placeSubmit: String { pick("Hae", "Search") }
    var findingPlace: String { pick("Haetaan paikkaa…", "Finding the place…") }
    var back: String { pick("Takaisin", "Back") }
    var searchElsewhere: String { pick("Hae toinen paikka", "Search another place") }

    /// What a lookup that found nothing came to: a heading, and what to do.
    func lookupNote(_ lookup: SearchModel.Lookup) -> (title: String, body: String)? {
        switch lookup {
        case .notFound(let query):
            (pick("Paikkaa ”\(query)” ei löytynyt", "No place found for “\(query)”"), pick("Tarkista kirjoitusasu tai kokeile lähintä kaupunkia.", "Check the spelling or try the nearest town."))
        case .offline:
            (pick("Ei verkkoyhteyttä", "You're offline"), pick("Paikan haku tarvitsee yhteyden. Yritä uudelleen, kun yhteys palaa.", "Place search needs a connection. Try again when it returns."))
        case .failed:
            (pick("Paikan haku ei onnistunut juuri nyt", "Couldn't search for the place right now"), pick("Vika on palvelussa, ei laitteessasi. Yritä hetken päästä uudelleen.", "The fault is in the service, not your device. Try again in a moment."))
        case .timedOut:
            (pick("Haku ei vastannut ajoissa", "The search didn't answer in time"), pick("Yhteys voi olla hidas. Yritä uudelleen.", "The connection may be slow. Try again."))
        case .idle, .finding:
            nil
        }
    }

    // MARK: Results

    func openNow(_ count: Int) -> String {
        switch count {
        case 0: pick("Lähistöllä ei ole yhtään apteekkia auki", "No pharmacy nearby is open")
        case 1: pick("Yksi apteekki auki juuri nyt", "One pharmacy open right now")
        default: pick("\(count) apteekkia auki juuri nyt", "\(count) pharmacies open right now")
        }
    }

    var resultsTitle: String { pick("Apteekit lähelläsi", "Pharmacies near you") }
    /// The bar over the map: where the results are from when no place was searched and they don't agree on a town.
    var nearYou: String { pick("Lähelläsi", "Near you") }
    /// The bar's second line: how many are open, and at what time that was true.
    func openAt(_ count: Int, _ instant: Int) -> String {
        count == 0
            ? pick("Ei yhtään auki \(format.time(of: instant))", "None open at \(format.time(of: instant))")
            : pick("\(count) auki \(format.time(of: instant))", "\(count) open at \(format.time(of: instant))")
    }
    /// The same where every pharmacy nearby is closed by its hours and pharmacies take turns: the one on duty may be among them.
    var dutyMayBeOpen: String { pick("Päivystävä voi olla auki", "Duty pharmacy may be open") }
    /// How many the list under the card holds, beside its heading in the way to it.
    func pharmacyCount(_ count: Int) -> String {
        count == 1 ? pick("1 apteekki", "1 pharmacy") : pick("\(count) apteekkia", "\(count) pharmacies")
    }
    /// The card's label when it shows a pharmacy the user picked, not the nearest open one.
    var picked: String { pick("Valitsemasi apteekki", "The pharmacy you picked") }
    /// The one press back from a picked pharmacy: to the nearest open one, or to the one that opens first when nothing is open.
    var backToNearestOpen: String { pick("Palaa lähimpään auki olevaan", "Back to the nearest open one") }
    var backToFirstToOpen: String { pick("Palaa ensimmäisenä avautuvaan", "Back to the one that opens first") }
    /// What the map says of the route it draws, to VoiceOver.
    func routeOnMap(_ name: String) -> String { pick("Kävelyreitti: \(name)", "Walking route: \(name)") }
    /// The sheet's grabber says what a press does.
    var showMore: String { pick("Näytä lisää", "Show more") }
    var showLess: String { pick("Näytä vähemmän", "Show less") }
    /// A press on a card: its pharmacy's details in full.
    func details(_ name: String) -> String { pick("Näytä tiedot: \(name)", "Show details: \(name)") }
    func updated(_ instant: Int) -> String {
        pick("Päivitetty \(format.time(of: instant))", "Updated at \(format.time(of: instant))")
    }
    var refresh: String { pick("Päivitä sijainti ja tulokset", "Update location and results") }
    /// For results around a searched place: the place stays, the statuses and the walks are new.
    var refreshPlace: String { pick("Päivitä tulokset", "Update the results") }
    func placeUpdated(_ place: String, _ instant: Int) -> String {
        pick("\(place). Päivitetty \(format.time(of: instant)).", "\(place). Updated at \(format.time(of: instant)).")
    }
    var nearestOpen: String { pick("Lähin auki nyt", "Nearest open now") }
    var opensFirst: String { pick("Avautuu ensimmäisenä", "Opens first") }
    var others: String { pick("Muut lähellä", "Others nearby") }
    var nearest: String { pick("Lähimmät apteekit", "Nearest pharmacies") }
    var byStraight: String { pick("Linnuntietä", "In a straight line") }
    var byWalking: String { pick("Kävelymatkan mukaan", "By walking time") }
    var straightLabel: String { pick("linnuntietä", "in a straight line") }
    func straight(_ meters: Double) -> String { "\(format.distance(meters)) \(straightLabel)" }
    func walking(_ distance: String) -> String { pick("\(distance) kävellen", "\(distance) on foot") }

    /// How far a pharmacy is, in the words each place needs: the web's `lib/travel.ts`. With a
    /// walk the minutes lead; without one the straight-line distance leads and is labelled as
    /// such, and no minutes are guessed.
    func travel(_ row: Row) -> Travel {
        if let walk = row.walk {
            let meters = format.distance(walk.meters)
            let minutes = format.minutes(walk.minutes)
            return Travel(primary: minutes, secondary: walking(meters), distance: meters, line: walking(minutes), spoken: "\(walking(format.minutes(walk.minutes, spoken: true))), \(meters)")
        }
        let meters = format.distance(row.meters)
        return Travel(primary: meters, secondary: straightLabel, distance: nil, line: straight(row.meters), spoken: straight(row.meters))
    }
    var fallbackName: String { pick("Apteekki", "Pharmacy") }
    var noPrescriptions: String { pick("Ei reseptilääkkeitä", "No prescriptions") }
    var map: String { pick("Kartta", "Map") }

    var approximateTitle: String { pick("Sijaintisi on likimääräinen", "Your location is approximate") }
    var approximateBody: String { pick("Etäisyydet voivat heittää.", "Distances may be off.") }

    var staleTitle: String { pick("Aukiolotiedot ovat vanhentuneet", "The opening hours are out of date") }
    func staleBody(fetched instant: Int) -> String {
        pick(
            "Tiedot haettiin \(format.day(of: instant)) eikä niistä voi enää päätellä, mikä on auki juuri nyt. Soita apteekkiin ennen kuin lähdet.",
            "The data was fetched on \(format.day(of: instant)). It is too old to tell what is open right now. Call the pharmacy before you go."
        )
    }

    // MARK: Ehditkö: will you make it before it closes

    var arrive: String { pick("Perillä", "Arrive") }
    var closes: String { pick("Sulkeutuu", "Closes") }
    func slack(_ minutes: Int, spoken: Bool = false) -> String {
        pick("\(format.minutes(minutes, spoken: spoken)) pelivaraa", "\(format.minutes(minutes, spoken: spoken)) to spare")
    }
    func arriveCloses(_ arrive: String, _ closes: String) -> String { pick("Perillä \(arrive), sulkeutuu \(closes)", "Arrive \(arrive), closes \(closes)") }
    /// The timeline as it is read aloud: "Perillä 20.44. Sulkeutuu 21.00. 16 minuuttia pelivaraa."
    func timelineSpoken(arrive: String, closes: String, slackMin: Int) -> String {
        "\(self.arrive) \(arrive). \(self.closes) \(closes). \(slack(slackMin, spoken: true))."
    }
    var tooLate: String { pick("Et ehdi ennen sulkemista", "You won't make it before closing") }
    func tooLateDetail(closes: String, arrive: String) -> String {
        pick("Sulkeutuu \(closes), olisit perillä \(arrive).", "Closes \(closes), you would arrive \(arrive).")
    }
    var nextOpen: String { pick("Seuraava auki", "Next open") }
    /// Under a far open pharmacy, when every nearer one is closed.
    func closerClosed(_ count: Int) -> String { pick("Lähemmät \(count) apteekkia ovat kiinni.", "The \(count) closer pharmacies are closed.") }
    /// Under an open pharmacy, when nearer ones have hours that can't be read: it is the nearest we know of.
    func closerUnknown(_ count: Int) -> String {
        count == 1
            ? pick("Lähempänä on yksi apteekki, jonka aukioloaikoja ei tiedetä.", "One closer pharmacy has no known opening hours.")
            : pick("Lähempänä on \(count) apteekkia, joiden aukioloaikoja ei tiedetä.", "\(count) closer pharmacies have no known opening hours.")
    }

    // MARK: A pharmacy's status

    func status(_ status: HoursStatus, zone: String, now: Int, deviceZone: String = TimeZone.current.identifier) -> String {
        // Across a border the times are the pharmacy's own, and the line says so.
        let local = Zone.offset(at: now, zone: zone) != Zone.offset(at: now, zone: deviceZone)
        func onItsClock(_ line: String) -> String { local ? pick("\(line) paikallista aikaa", "\(line) local time") : line }

        switch status {
        case .open(let closes) where closes - now >= Config.noClosingInSightSeconds:
            return open24
        case .open(let closes):
            let time = format.clockShort(LocalMoment(now: now, instant: closes, zone: zone, closing: true).time)
            return onItsClock(pick("Auki \(time) asti", "Open until \(time)"))
        case .soon(let closes):
            let time = format.clockShort(LocalMoment(now: now, instant: closes, zone: zone, closing: true).time)
            return onItsClock(pick("Sulkeutuu pian, \(time)", "Closes soon, \(time)"))
        case .open24:
            return open24
        case .closed(let opens?):
            let when = opensWhen(LocalMoment(now: now, instant: opens, zone: zone))
            return onItsClock(pick("Kiinni, avautuu \(when)", "Closed, opens \(when)"))
        case .closed(nil):
            return pick("Kiinni", "Closed")
        case .missing:
            return pick("Aukioloaikoja ei ole merkitty", "Hours not listed")
        case .unparseable(let raw):
            return pick("Aukioloajat epäselvät: ”\(raw)”", "Hours unclear: “\(raw)”")
        case .uncertain(let raw):
            return raw.isEmpty ? pick("Aukioloajat epävarmat", "Hours uncertain") : pick("Aukioloajat epävarmat (”\(raw)”)", "Hours uncertain (“\(raw)”)")
        case .stale:
            return pick("Aukioloajat voivat olla vanhentuneet", "Hours may be out of date")
        }
    }

    /// Old hours (`CheckedHours`): when they were last checked, "kesäkuussa 2024", and the call
    /// that makes sure, which follows as a link where there is a number.
    func checked(_ iso: String) -> String {
        pick("Aukioloajat tarkistettu \(format.inMonth(iso)).", "Hours last checked in \(format.inMonth(iso)).")
    }
    var checkedCall: String { pick("Varmista soittamalla.", "Call to make sure.") }

    private var open24: String { pick("Auki ympäri vuorokauden", "Open 24 hours") }

    /// When a closed pharmacy opens: "klo 9", "huomenna klo 9", "ma klo 9".
    func opensWhen(_ moment: LocalMoment) -> String {
        let time = format.clockShort(moment.time)
        switch moment.day {
        case .today: return time
        case .tomorrow: return pick("huomenna \(time)", "tomorrow \(time)")
        default: return "\(weekday(moment.day)) \(time)"
        }
    }

    private func weekday(_ day: DayLabel) -> String {
        switch day {
        case .mo: pick("ma", "Mon")
        case .tu: pick("ti", "Tue")
        case .we: pick("ke", "Wed")
        case .th: pick("to", "Thu")
        case .fr: pick("pe", "Fri")
        case .sa: pick("la", "Sat")
        case .su: pick("su", "Sun")
        case .today, .tomorrow: ""
        }
    }

    // MARK: A pharmacy's sheet

    var close: String { pick("Sulje", "Close") }
    var route: String { pick("Reitti", "Route") }
    /// What the route button does, for a screen reader. Too far to walk: the map app picks how to get there.
    func routeLabel(_ name: String, walking: Bool) -> String {
        walking ? pick("Reitti kävellen: \(name)", "Route on foot to \(name)") : pick("Reitti: \(name)", "Route to \(name)")
    }
    var call: String { pick("Soita", "Call") }
    func callLabel(_ name: String) -> String { pick("Soita: \(name)", "Call \(name)") }
    var showDetails: String { pick("Näytä tiedot", "Show details") }

    var hours: String { pick("Aukioloajat", "Opening hours") }
    var accessibility: String { pick("Esteettömyys", "Accessibility") }
    var phone: String { pick("Puhelin", "Phone") }
    var email: String { pick("Sähköposti", "Email") }
    var website: String { pick("Verkkosivu", "Website") }
    func wheelchair(_ value: Wheelchair) -> String {
        switch value {
        case .yes: pick("Esteetön", "Step-free")
        case .limited: pick("Osittain", "Partly")
        case .no: pick("Ei esteetön", "Not step-free")
        }
    }

    /// Under "Reitti" on the route button: where it opens.
    var appleIn: String { pick("Apple Kartoissa", "in Apple Maps") }
    /// The other map app, as a row.
    var googleRoute: String { pick("Reitti Google Mapsissa", "Route in Google Maps") }
    /// A row of the card and of the details: this as its title, the pharmacy and how far under it.
    var outOfStockTitle: String { pick("Ei varastossa? Seuraava auki", "Not in stock? Next open") }
    /// The second line of that row: "Kampin apteekki, 4 min, auki klo 19 asti".
    func nextDetails(_ row: Row, now: Int, deviceZone: String = TimeZone.current.identifier) -> String {
        let status = status(row.status, zone: row.pharmacy.zone, now: now, deviceZone: deviceZone)
        return [row.pharmacy.name ?? fallbackName, row.showsStreet ? row.pharmacy.street : nil, travel(row).primary, status.prefix(1).lowercased() + status.dropFirst()]
            .compactMap { $0 }
            .joined(separator: ", ")
    }
    var handOff: String {
        pick("Reitti avautuu karttasovelluksessa, ja linkissä on vain apteekin sijainti.", "The route opens in the map app, and the link carries only the pharmacy's position.")
    }
    var source: String { pick("Tiedot: OpenStreetMap.", "Data: OpenStreetMap.") }
    /// `date` is the check date of the opening hours, "YYYY-MM-DD".
    func sourceChecked(_ date: String) -> String {
        pick("Tiedot: OpenStreetMap, aukioloajat tarkistettu \(format.date(date)).", "Data: OpenStreetMap, opening hours checked \(format.date(date)).")
    }
    /// The way to correct the data: the question, and the link after it, which ends the sentence.
    var wrong: String { pick("Väärät tiedot?", "Wrong details?") }
    var fix: String { pick("Korjaa OpenStreetMapissa", "Fix them on OpenStreetMap") }
    func fixLabel(_ name: String) -> String { pick("Korjaa OpenStreetMapissa: \(name)", "Fix on OpenStreetMap: \(name)") }

    /// One line of the week's hours, as a door sign reads: "Joka päivä 8.00–24.00", "Ma–pe 8.00–21.00", "Su suljettu".
    func weekLine(_ line: WeekLine) -> String { "\(daysLabel(line.days)) \(dayHours(line.hours))" }

    /// Weekdays as a door sign names them: "Joka päivä", "Ma–pe", "La", "Ma–ke, pe". 0 is Monday.
    func daysLabel(_ days: [Int]) -> String {
        if days.count == DayLabel.weekdays.count { return pick("Joka päivä", "Every day") }
        func name(_ day: Int) -> String { DayLabel.weekdays.indices.contains(day) ? weekday(DayLabel.weekdays[day]) : "" }
        let text = Week.runs(days)
            .map { $0.lowerBound == $0.upperBound ? name($0.lowerBound) : "\(name($0.lowerBound))–\(name($0.upperBound))" }
            .joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// The hours of a day or a group of days: "8.00–21.00", "8.00–12.00, 13.00–17.00", "suljettu".
    func dayHours(_ hours: DayHours) -> String {
        switch hours {
        case .open(let ranges): ranges.map { "\(format.clock($0.from))–\(format.clock($0.to))" }.joined(separator: ", ")
        case .closed: pick("suljettu", "closed")
        case .allDay: pick("ympäri vuorokauden", "open 24 hours")
        case .unknown: pick("ei tiedossa", "not known")
        }
    }

    // MARK: A prescription from another country: the banner and the counter card (the web's `banner` and `counter`)

    var bannerTitle: String { pick("Resepti kotimaasta?", "Prescription from home?") }
    var bannerHome: String { pick("Reseptin maa", "Country of the prescription") }
    var bannerChoose: String { pick("Valitse maa", "Choose a country") }
    var bannerOther: String { pick("Muu maa", "Another country") }
    var bannerAsk: String {
        pick("Valitse maa, jossa reseptisi on kirjoitettu, niin näet, käykö se täällä.", "Choose the country your prescription was written in to see whether it works here.")
    }
    var bannerElectronic: String { pick("Sähköinen resepti", "Electronic prescription") }
    var bannerPaper: String { pick("Paperinen resepti", "Paper prescription") }
    /// The research trip was made with prescriptions from Finland: every line of it is shown under these words.
    var bannerField: String { pick("Suomalaisella reseptillä.", "With a prescription from Finland.") }
    var bannerPharmacist: String { pick("Jos ensimmäinen vastaus on ei, pyydä farmaseuttia.", "If the first answer is no, ask for the pharmacist.") }
    var bannerMore: String { pick("Lisätiedot ja lähteet", "Details and sources") }
    var bannerRequired: String { pick("Paperisessa reseptissä pitää olla vähintään:", "A paper prescription has to show at least:") }
    var bannerSources: String { pick("Lähteet", "Sources") }
    /// A source's page: its own date where it shows one, and the day it was read.
    func pageDated(updated: String?, checked: String) -> String {
        if let updated {
            return pick("Sivu päivitetty \(format.date(updated)), luettu \(format.date(checked)).", "Page updated \(format.date(updated)), read \(format.date(checked)).")
        }
        return pick("Luettu \(format.date(checked)).", "Read \(format.date(checked)).")
    }
    func sourcesRead(_ date: String) -> String { pick("Viralliset lähteet luettu \(format.date(date)).", "Official sources read \(format.date(date)).") }

    var showAtCounter: String { pick("Näytä apteekissa", "Show at the counter") }
    func counterCardIn(_ inLanguage: String) -> String { pick("Apteekkikortti \(inLanguage)", "The card \(inLanguage)") }
    func showAtCounterLabel(_ inLanguage: String) -> String { pick("Näytä apteekissa: apteekkikortti \(inLanguage)", "Show at the counter: the card \(inLanguage)") }

    var counterTitle: String { pick("Näytä tämä apteekissa", "Show this at the pharmacy") }
    var counterFormat: String { pick("Reseptin muoto", "Prescription format") }
    func counterFormatName(_ format: Guidance.Format) -> String {
        switch format {
        case .ePrescription: pick("E-resepti", "E-prescription")
        case .paper: pick("Paperiresepti", "Paper prescription")
        case .doctorSends: pick("Lääkäri lähettää", "Doctor sends it")
        }
    }
    var counterIfNotFound: String { pick("Jos myyjä ei löydä reseptiä", "If the assistant can't find the prescription") }
    var counterIfRefused: String { pick("Jos myyjä ei hyväksy reseptiä", "If the assistant won't accept the prescription") }
    var counterUnreviewed: String { pick("Käännös tarkistamatta", "Unreviewed translation") }
    var counterAwake: String { pick("Näyttö pysyy päällä.", "The screen stays on.") }

    // MARK: When something is in the way

    var retry: String { pick("Yritä uudelleen", "Try again") }
    var openSettings: String { pick("Avaa Asetukset", "Open Settings") }

    func title(of problem: Problem) -> String {
        switch problem {
        case .denied: pick("Sijainti on estetty tältä sovellukselta", "Location access is off for this app")
        case .unavailable: pick("Laitteesi ei löytänyt sijaintiasi", "Your device couldn't find your location")
        case .timeout: pick("Sijainnin haku kestää liian kauan", "Finding your location is taking too long")
        case .offline: pick("Ei verkkoyhteyttä", "You're offline")
        case .failed: pick("Apteekkien haku ei onnistunut juuri nyt", "Couldn't load pharmacies right now")
        case .none: pick("OpenStreetMapissa ei ole apteekkeja 50\(Format.nbsp)kilometrin säteellä", "No pharmacies within 50\(Format.nbsp)kilometres in OpenStreetMap")
        case .notCovered: pick("\(Brand.name) ei vielä kata tätä maata", "\(Brand.name) doesn't cover this country yet")
        }
    }

    func body(of problem: Problem) -> String? {
        switch problem {
        case .denied: pick("Voit sallia sen Asetuksista.", "You can allow it in Settings.")
        case .unavailable: pick("Tarkista, että laitteen sijaintipalvelut ovat päällä.", "Check that location services are on for your device.")
        case .timeout: nil
        case .offline: pick("Yritä uudelleen, kun yhteys palaa. Kadulla apteekin tunnistaa vihreästä valorististä.", "Try again when the connection returns. On the street, a pharmacy is the lit green cross.")
        case .failed: pick("Vika on palvelussa, ei laitteessasi. Yritä hetken päästä uudelleen.", "The fault is in the service, not your device. Try again in a moment.")
        case .none, .notCovered: nil
        }
    }

    // MARK: The footer

    var emergency: String { pick("Hätätilanteessa soita 112", "In an emergency, call 112") }
    var distancesStraight: String { pick("Etäisyydet ovat linnuntietä.", "Distances are straight lines.") }
    var distancesWalking: String { pick("Etäisyydet ovat kävelyreittejä.", "Distances are walking routes.") }
    func fetched(_ instant: Int) -> String {
        // A Finnish date ends in a full stop of its own ("22.11."): no second one after it.
        pick("Tiedot: OpenStreetMap, haettu \(format.day(of: instant))", "Data: OpenStreetMap, fetched \(format.day(of: instant)).")
    }
    var osm: String { pick("© OpenStreetMapin tekijät", "© OpenStreetMap contributors") }
    var privacy: String { pick("Sijaintiasi ei tallenneta.", "Your location is not saved.") }
    /// At home the prescription's section is not shown: this brings it up, for a prescription from another country.
    var footerPrescription: String { pick("Resepti toisesta maasta?", "A prescription from another country?") }
    /// The last line on two, on the first window.
    var projectLines: String { pick("Janne Lapin työhakemusprojekti.\nEi Treat Healthin palvelu.", "A job application project by Janne Lappi.\nNot affiliated with Treat Health.") }
    var project: String { pick("Janne Lapin työhakemusprojekti. Ei Treat Healthin palvelu.", "A job application project by Janne Lappi. Not affiliated with Treat Health.") }
}

/// How far a pharmacy is, in the words each place needs (`Texts.travel`).
struct Travel: Equatable, Sendable {
    /// The large number: walking minutes, or the distance when only the straight line is known. "3 min", "1,1 km".
    var primary: String
    /// The small line under it in the card and the sheet: "220 m kävellen", or "linnuntietä".
    var secondary: String
    /// The distance alone, under the minutes in a row of the list. Nil when the primary already is the distance.
    var distance: String?
    /// All of it on one line, where there is no room beside the name: "3 min kävellen", "1,1 km linnuntietä".
    var line: String
    /// For VoiceOver, with the unit in full words: "3 minuuttia kävellen, 220 m", "1,1 km linnuntietä".
    var spoken: String
}

private struct TextsKey: EnvironmentKey {
    static let defaultValue = Texts(.current)
}

extension EnvironmentValues {
    var texts: Texts {
        get { self[TextsKey.self] }
        set { self[TextsKey.self] = newValue }
    }
}
