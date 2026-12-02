import SwiftUI

/// Every string of the app, Finnish first, then Swedish and English, side by side: the web's
/// `lib/i18n/fi.ts`, `sv.ts` and `en.ts` for the views this app has. The wording is the web's
/// where the web has the same line. Sentence case, plain verbs, no exclamation marks.
/// The Swedish is the Swedish of Finland, and a draft until Janne has read it (DESIGN-LOG.md, 2 Dec 2026).
struct Texts: Sendable {
    let language: Language
    let format: Format

    init(_ language: Language) {
        self.language = language
        self.format = Format(language: language)
    }

    private func pick(_ fi: String, _ sv: String, _ en: String) -> String {
        switch language {
        case .fi: fi
        case .sv: sv
        case .en: en
        }
    }

    // MARK: The first window

    var headline: String { pick("Löydä lähin auki oleva apteekki", "Hitta närmaste öppna apotek", "Find the nearest open pharmacy") }
    var locate: String { pick("Näytä apteekit lähelläni", "Visa apotek nära mig", "Show pharmacies near me") }
    var locating: String { pick("Haetaan sijaintiasi…", "Söker din position…", "Finding your location…") }
    var searching: String { pick("Haetaan apteekkeja…", "Söker apotek…", "Finding pharmacies…") }

    // MARK: The place search

    var searchPlace: String { pick("Hae paikan nimellä", "Sök med platsens namn", "Search by place name") }
    var placeLabel: String { pick("Paikka", "Plats", "Place") }
    var placePlaceholder: String { pick("Esim. Kamppi tai Riika", "T.ex. Kampen eller Riga", "E.g. Kamppi or Riga") }
    var placeSubmit: String { pick("Hae", "Sök", "Search") }
    var findingPlace: String { pick("Haetaan paikkaa…", "Söker platsen…", "Finding the place…") }
    var back: String { pick("Takaisin", "Tillbaka", "Back") }
    var searchElsewhere: String { pick("Hae toinen paikka", "Sök en annan plats", "Search another place") }

    /// What a lookup that found nothing came to: a heading, and what to do.
    func lookupNote(_ lookup: SearchModel.Lookup) -> (title: String, body: String)? {
        switch lookup {
        case .notFound(let query):
            (pick("Paikkaa ”\(query)” ei löytynyt", "Platsen ”\(query)” hittades inte", "No place found for “\(query)”"), pick("Tarkista kirjoitusasu tai kokeile lähintä kaupunkia.", "Kontrollera stavningen eller pröva närmaste stad.", "Check the spelling or try the nearest town."))
        case .offline:
            (pick("Ei verkkoyhteyttä", "Ingen nätanslutning", "You're offline"), pick("Paikan haku tarvitsee yhteyden. Yritä uudelleen, kun yhteys palaa.", "Platssökningen behöver en anslutning. Försök igen när anslutningen kommer tillbaka.", "Place search needs a connection. Try again when it returns."))
        case .failed:
            (pick("Paikan haku ei onnistunut juuri nyt", "Det gick inte att söka platsen just nu", "Couldn't search for the place right now"), pick("Vika on palvelussa, ei laitteessasi. Yritä hetken päästä uudelleen.", "Felet är i tjänsten, inte i din enhet. Försök igen om en stund.", "The fault is in the service, not your device. Try again in a moment."))
        case .timedOut:
            (pick("Haku ei vastannut ajoissa", "Sökningen svarade inte i tid", "The search didn't answer in time"), pick("Yhteys voi olla hidas. Yritä uudelleen.", "Anslutningen kan vara långsam. Försök igen.", "The connection may be slow. Try again."))
        case .idle, .finding:
            nil
        }
    }

    // MARK: Results

    func openNow(_ count: Int) -> String {
        switch count {
        case 0: pick("Lähistöllä ei ole yhtään apteekkia auki", "Inget apotek i närheten är öppet", "No pharmacy nearby is open")
        case 1: pick("Yksi apteekki auki juuri nyt", "Ett apotek öppet just nu", "One pharmacy open right now")
        default: pick("\(count) apteekkia auki juuri nyt", "\(count) apotek öppna just nu", "\(count) pharmacies open right now")
        }
    }

    var resultsTitle: String { pick("Apteekit lähelläsi", "Apotek nära dig", "Pharmacies near you") }
    /// The bar over the map: where the results are from when no place was searched and they don't agree on a town.
    var nearYou: String { pick("Lähelläsi", "Nära dig", "Near you") }
    /// The bar's second line: how many are open, and at what time that was true.
    func openAt(_ count: Int, _ instant: Int) -> String {
        count == 0
            ? pick("Ei yhtään auki \(format.time(of: instant))", "Inget öppet \(format.time(of: instant))", "None open at \(format.time(of: instant))")
            : pick("\(count) auki \(format.time(of: instant))", count == 1 ? "1 öppet \(format.time(of: instant))" : "\(count) öppna \(format.time(of: instant))", "\(count) open at \(format.time(of: instant))")
    }
    /// The same where every pharmacy nearby is closed by its hours and pharmacies take turns: the one on duty may be among them.
    var dutyMayBeOpen: String { pick("Päivystävä voi olla auki", "Jourapoteket kan vara öppet", "Duty pharmacy may be open") }
    /// How many the list under the card holds, beside its heading in the way to it.
    func pharmacyCount(_ count: Int) -> String {
        count == 1 ? pick("1 apteekki", "1 apotek", "1 pharmacy") : pick("\(count) apteekkia", "\(count) apotek", "\(count) pharmacies")
    }
    /// The card's label when it shows a pharmacy the user picked, not the nearest open one.
    var picked: String { pick("Valitsemasi apteekki", "Apoteket du valde", "The pharmacy you picked") }
    /// The one press back from a picked pharmacy: to the nearest open one, or to the one that opens first when nothing is open.
    var backToNearestOpen: String { pick("Palaa lähimpään auki olevaan", "Tillbaka till närmaste öppna", "Back to the nearest open one") }
    var backToFirstToOpen: String { pick("Palaa ensimmäisenä avautuvaan", "Tillbaka till det som öppnar först", "Back to the one that opens first") }
    /// What the map says of the route it draws, to VoiceOver.
    func routeOnMap(_ name: String) -> String { pick("Kävelyreitti: \(name)", "Gångrutt: \(name)", "Walking route: \(name)") }
    /// The sheet's grabber says what a press does.
    var showMore: String { pick("Näytä lisää", "Visa mer", "Show more") }
    var showLess: String { pick("Näytä vähemmän", "Visa mindre", "Show less") }
    /// A press on a card: its pharmacy's details in full.
    func details(_ name: String) -> String { pick("Näytä tiedot: \(name)", "Visa uppgifter: \(name)", "Show details: \(name)") }
    func updated(_ instant: Int) -> String {
        pick("Päivitetty \(format.time(of: instant))", "Uppdaterat \(format.time(of: instant))", "Updated at \(format.time(of: instant))")
    }
    var refresh: String { pick("Päivitä sijainti ja tulokset", "Uppdatera position och resultat", "Update location and results") }
    /// For results around a searched place: the place stays, the statuses and the walks are new.
    var refreshPlace: String { pick("Päivitä tulokset", "Uppdatera resultaten", "Update the results") }
    func placeUpdated(_ place: String, _ instant: Int) -> String {
        pick("\(place). Päivitetty \(format.time(of: instant)).", "\(place). Uppdaterat \(format.time(of: instant)).", "\(place). Updated at \(format.time(of: instant)).")
    }
    var nearestOpen: String { pick("Lähin auki nyt", "Närmaste öppna nu", "Nearest open now") }
    var opensFirst: String { pick("Avautuu ensimmäisenä", "Öppnar först", "Opens first") }
    var others: String { pick("Muut lähellä", "Andra i närheten", "Others nearby") }
    var nearest: String { pick("Lähimmät apteekit", "Närmaste apotek", "Nearest pharmacies") }
    var byStraight: String { pick("Linnuntietä", "Fågelvägen", "In a straight line") }
    var byWalking: String { pick("Kävelymatkan mukaan", "Enligt gångavstånd", "By walking time") }
    var straightLabel: String { pick("linnuntietä", "fågelvägen", "in a straight line") }
    func straight(_ meters: Double) -> String { "\(format.distance(meters)) \(straightLabel)" }
    func walking(_ distance: String) -> String { pick("\(distance) kävellen", "\(distance) till fots", "\(distance) on foot") }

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
    var fallbackName: String { pick("Apteekki", "Apotek", "Pharmacy") }
    var noPrescriptions: String { pick("Ei reseptilääkkeitä", "Inga receptbelagda läkemedel", "No prescriptions") }
    var map: String { pick("Kartta", "Karta", "Map") }

    var approximateTitle: String { pick("Sijaintisi on likimääräinen", "Din position är ungefärlig", "Your location is approximate") }
    var approximateBody: String { pick("Etäisyydet voivat heittää.", "Avstånden kan vara lite fel.", "Distances may be off.") }

    var staleTitle: String { pick("Aukiolotiedot ovat vanhentuneet", "Uppgifterna om öppettider är föråldrade", "The opening hours are out of date") }
    func staleBody(fetched instant: Int) -> String {
        pick(
            "Tiedot haettiin \(format.day(of: instant)) eikä niistä voi enää päätellä, mikä on auki juuri nyt. Soita apteekkiin ennen kuin lähdet.",
            "Uppgifterna hämtades \(format.day(of: instant)), och det går inte längre att säga utifrån dem vad som är öppet just nu. Ring apoteket innan du går.",
            "The data was fetched on \(format.day(of: instant)). It is too old to tell what is open right now. Call the pharmacy before you go."
        )
    }

    // MARK: Ehditkö: will you make it before it closes

    var arrive: String { pick("Perillä", "Framme", "Arrive") }
    var closes: String { pick("Sulkeutuu", "Stänger", "Closes") }
    func slack(_ minutes: Int, spoken: Bool = false) -> String {
        pick("\(format.minutes(minutes, spoken: spoken)) pelivaraa", "\(format.minutes(minutes, spoken: spoken)) till godo", "\(format.minutes(minutes, spoken: spoken)) to spare")
    }
    func arriveCloses(_ arrive: String, _ closes: String) -> String { pick("Perillä \(arrive), sulkeutuu \(closes)", "Framme \(arrive), stänger \(closes)", "Arrive \(arrive), closes \(closes)") }
    /// The timeline as it is read aloud: "Perillä 20.44. Sulkeutuu 21.00. 16 minuuttia pelivaraa."
    func timelineSpoken(arrive: String, closes: String, slackMin: Int) -> String {
        "\(self.arrive) \(arrive). \(self.closes) \(closes). \(slack(slackMin, spoken: true))."
    }
    var tooLate: String { pick("Et ehdi ennen sulkemista", "Du hinner inte före stängning", "You won't make it before closing") }
    func tooLateDetail(closes: String, arrive: String) -> String {
        pick("Sulkeutuu \(closes), olisit perillä \(arrive).", "Stänger \(closes), du skulle vara framme \(arrive).", "Closes \(closes), you would arrive \(arrive).")
    }
    var nextOpen: String { pick("Seuraava auki", "Nästa öppna", "Next open") }
    /// Under a far open pharmacy, when every nearer one is closed.
    func closerClosed(_ count: Int) -> String { pick("Lähemmät \(count) apteekkia ovat kiinni.", count == 1 ? "Det närmare apoteket är stängt." : "De \(count) närmare apoteken är stängda.", "The \(count) closer pharmacies are closed.") }
    /// Under an open pharmacy, when nearer ones have hours that can't be read: it is the nearest we know of.
    func closerUnknown(_ count: Int) -> String {
        count == 1
            ? pick("Lähempänä on yksi apteekki, jonka aukioloaikoja ei tiedetä.", "Närmare finns ett apotek vars öppettider inte är kända.", "One closer pharmacy has no known opening hours.")
            : pick("Lähempänä on \(count) apteekkia, joiden aukioloaikoja ei tiedetä.", "Närmare finns \(count) apotek vars öppettider inte är kända.", "\(count) closer pharmacies have no known opening hours.")
    }

    // MARK: A pharmacy's status

    func status(_ status: HoursStatus, zone: String, now: Int, deviceZone: String = TimeZone.current.identifier) -> String {
        // Across a border the times are the pharmacy's own, and the line says so.
        let local = Zone.offset(at: now, zone: zone) != Zone.offset(at: now, zone: deviceZone)
        func onItsClock(_ line: String) -> String { local ? pick("\(line) paikallista aikaa", "\(line) lokal tid", "\(line) local time") : line }

        switch status {
        case .open(let closes) where closes - now >= Config.noClosingInSightSeconds:
            return open24
        case .open(let closes):
            let time = format.clockShort(LocalMoment(now: now, instant: closes, zone: zone, closing: true).time)
            return onItsClock(pick("Auki \(time) asti", "Öppet till \(time)", "Open until \(time)"))
        case .soon(let closes):
            let time = format.clockShort(LocalMoment(now: now, instant: closes, zone: zone, closing: true).time)
            return onItsClock(pick("Sulkeutuu pian, \(time)", "Stänger snart, \(time)", "Closes soon, \(time)"))
        case .open24:
            return open24
        case .closed(let opens?):
            let when = opensWhen(LocalMoment(now: now, instant: opens, zone: zone))
            return onItsClock(pick("Kiinni, avautuu \(when)", "Stängt, öppnar \(when)", "Closed, opens \(when)"))
        case .closed(nil):
            return pick("Kiinni", "Stängt", "Closed")
        case .missing:
            return pick("Aukioloaikoja ei ole merkitty", "Öppettiderna är inte angivna", "Hours not listed")
        case .unparseable(let raw):
            return pick("Aukioloajat epäselvät: ”\(raw)”", "Öppettiderna är oklara: ”\(raw)”", "Hours unclear: “\(raw)”")
        case .uncertain(let raw):
            return raw.isEmpty ? pick("Aukioloajat epävarmat", "Öppettiderna är osäkra", "Hours uncertain") : pick("Aukioloajat epävarmat (”\(raw)”)", "Öppettiderna är osäkra (”\(raw)”)", "Hours uncertain (“\(raw)”)")
        case .stale:
            return pick("Aukioloajat voivat olla vanhentuneet", "Öppettiderna kan vara föråldrade", "Hours may be out of date")
        }
    }

    /// Old hours (`CheckedHours`): when they were last checked, "kesäkuussa 2024", and the call
    /// that makes sure, which follows as a link where there is a number.
    func checked(_ iso: String) -> String {
        pick("Aukioloajat tarkistettu \(format.inMonth(iso)).", "Öppettiderna kontrollerades i \(format.inMonth(iso)).", "Hours last checked in \(format.inMonth(iso)).")
    }
    var checkedCall: String { pick("Varmista soittamalla.", "Ring och kontrollera.", "Call to make sure.") }

    private var open24: String { pick("Auki ympäri vuorokauden", "Öppet dygnet runt", "Open 24 hours") }

    /// When a closed pharmacy opens: "klo 9", "huomenna klo 9", "ma klo 9".
    func opensWhen(_ moment: LocalMoment) -> String {
        let time = format.clockShort(moment.time)
        switch moment.day {
        case .today: return time
        case .tomorrow: return pick("huomenna \(time)", "i morgon \(time)", "tomorrow \(time)")
        default: return "\(weekday(moment.day)) \(time)"
        }
    }

    private func weekday(_ day: DayLabel) -> String {
        switch day {
        case .mo: pick("ma", "må", "Mon")
        case .tu: pick("ti", "ti", "Tue")
        case .we: pick("ke", "on", "Wed")
        case .th: pick("to", "to", "Thu")
        case .fr: pick("pe", "fr", "Fri")
        case .sa: pick("la", "lö", "Sat")
        case .su: pick("su", "sö", "Sun")
        case .today, .tomorrow: ""
        }
    }

    // MARK: A pharmacy's sheet

    var close: String { pick("Sulje", "Stäng", "Close") }
    var route: String { pick("Reitti", "Rutt", "Route") }
    /// What the route button does, for a screen reader. Too far to walk: the map app picks how to get there.
    func routeLabel(_ name: String, walking: Bool) -> String {
        walking ? pick("Reitti kävellen: \(name)", "Rutt till fots: \(name)", "Route on foot to \(name)") : pick("Reitti: \(name)", "Rutt: \(name)", "Route to \(name)")
    }
    var call: String { pick("Soita", "Ring", "Call") }
    func callLabel(_ name: String) -> String { pick("Soita: \(name)", "Ring: \(name)", "Call \(name)") }
    var showDetails: String { pick("Näytä tiedot", "Visa uppgifter", "Show details") }

    var hours: String { pick("Aukioloajat", "Öppettider", "Opening hours") }
    var accessibility: String { pick("Esteettömyys", "Tillgänglighet", "Accessibility") }
    var phone: String { pick("Puhelin", "Telefon", "Phone") }
    var email: String { pick("Sähköposti", "E-post", "Email") }
    var website: String { pick("Verkkosivu", "Webbplats", "Website") }
    func wheelchair(_ value: Wheelchair) -> String {
        switch value {
        case .yes: pick("Esteetön", "Tillgängligt", "Step-free")
        case .limited: pick("Osittain", "Delvis", "Partly")
        case .no: pick("Ei esteetön", "Inte tillgängligt", "Not step-free")
        }
    }

    /// Under "Reitti" on the route button: where it opens.
    var appleIn: String { pick("Apple Kartoissa", "i Apple Kartor", "in Apple Maps") }
    /// The other map app, as a row.
    var googleRoute: String { pick("Reitti Google Mapsissa", "Rutt i Google Maps", "Route in Google Maps") }
    /// A row of the card and of the details: this as its title, the pharmacy and how far under it.
    var outOfStockTitle: String { pick("Ei varastossa? Seuraava auki", "Inte i lager? Nästa öppna", "Not in stock? Next open") }
    /// The second line of that row: "Kampin apteekki, 4 min, auki klo 19 asti".
    func nextDetails(_ row: Row, now: Int, deviceZone: String = TimeZone.current.identifier) -> String {
        let status = status(row.status, zone: row.pharmacy.zone, now: now, deviceZone: deviceZone)
        return [row.pharmacy.name ?? fallbackName, row.showsStreet ? row.pharmacy.street : nil, travel(row).primary, status.prefix(1).lowercased() + status.dropFirst()]
            .compactMap { $0 }
            .joined(separator: ", ")
    }
    var handOff: String {
        pick("Reitti avautuu karttasovelluksessa, ja linkissä on vain apteekin sijainti.", "Rutten öppnas i kartappen, och länken innehåller bara apotekets läge.", "The route opens in the map app, and the link carries only the pharmacy's position.")
    }
    var source: String { pick("Tiedot: OpenStreetMap.", "Uppgifter: OpenStreetMap.", "Data: OpenStreetMap.") }
    /// `date` is the check date of the opening hours, "YYYY-MM-DD".
    func sourceChecked(_ date: String) -> String {
        pick("Tiedot: OpenStreetMap, aukioloajat tarkistettu \(format.date(date)).", "Uppgifter: OpenStreetMap, öppettiderna kontrollerade \(format.date(date)).", "Data: OpenStreetMap, opening hours checked \(format.date(date)).")
    }
    /// The way to correct the data: the question, and the link after it, which ends the sentence.
    var wrong: String { pick("Väärät tiedot?", "Fel uppgifter?", "Wrong details?") }
    var fix: String { pick("Korjaa OpenStreetMapissa", "Rätta i OpenStreetMap", "Fix them on OpenStreetMap") }
    func fixLabel(_ name: String) -> String { pick("Korjaa OpenStreetMapissa: \(name)", "Rätta i OpenStreetMap: \(name)", "Fix on OpenStreetMap: \(name)") }

    /// One line of the week's hours, as a door sign reads: "Joka päivä 8.00–24.00", "Ma–pe 8.00–21.00", "Su suljettu".
    func weekLine(_ line: WeekLine) -> String { "\(daysLabel(line.days)) \(dayHours(line.hours))" }

    /// Weekdays as a door sign names them: "Joka päivä", "Ma–pe", "La", "Ma–ke, pe". 0 is Monday.
    func daysLabel(_ days: [Int]) -> String {
        if days.count == DayLabel.weekdays.count { return pick("Joka päivä", "Varje dag", "Every day") }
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
        case .closed: pick("suljettu", "stängt", "closed")
        case .allDay: pick("ympäri vuorokauden", "dygnet runt", "open 24 hours")
        case .unknown: pick("ei tiedossa", "okänt", "not known")
        }
    }

    // MARK: A prescription from another country: the banner and the counter card (the web's `banner` and `counter`)

    var bannerTitle: String { pick("Resepti kotimaasta?", "Recept från hemlandet?", "Prescription from home?") }
    var bannerHome: String { pick("Reseptin maa", "Receptets land", "Country of the prescription") }
    var bannerChoose: String { pick("Valitse maa", "Välj land", "Choose a country") }
    var bannerOther: String { pick("Muu maa", "Annat land", "Another country") }
    var bannerAsk: String {
        pick("Valitse maa, jossa reseptisi on kirjoitettu, niin näet, käykö se täällä.", "Välj landet där ditt recept är skrivet, så ser du om det kan användas här.", "Choose the country your prescription was written in to see whether it works here.")
    }
    var bannerElectronic: String { pick("Sähköinen resepti", "Elektroniskt recept", "Electronic prescription") }
    var bannerPaper: String { pick("Paperinen resepti", "Pappersrecept", "Paper prescription") }
    /// The research trip was made with prescriptions from Finland: every line of it is shown under these words.
    var bannerField: String { pick("Suomalaisella reseptillä.", "Med finländskt recept.", "With a prescription from Finland.") }
    var bannerPharmacist: String { pick("Jos ensimmäinen vastaus on ei, pyydä farmaseuttia.", "Om det första svaret är nej, be att få tala med en farmaceut.", "If the first answer is no, ask for the pharmacist.") }
    var bannerMore: String { pick("Lisätiedot ja lähteet", "Mer information och källor", "Details and sources") }
    var bannerRequired: String { pick("Paperisessa reseptissä pitää olla vähintään:", "Ett pappersrecept måste innehålla minst:", "A paper prescription has to show at least:") }
    var bannerSources: String { pick("Lähteet", "Källor", "Sources") }
    /// A source's page: its own date where it shows one, and the day it was read.
    func pageDated(updated: String?, checked: String) -> String {
        if let updated {
            return pick("Sivu päivitetty \(format.date(updated)), luettu \(format.date(checked)).", "Sidan uppdaterad \(format.date(updated)), läst \(format.date(checked)).", "Page updated \(format.date(updated)), read \(format.date(checked)).")
        }
        return pick("Luettu \(format.date(checked)).", "Läst \(format.date(checked)).", "Read \(format.date(checked)).")
    }
    func sourcesRead(_ date: String) -> String { pick("Viralliset lähteet luettu \(format.date(date)).", "De officiella källorna lästa \(format.date(date)).", "Official sources read \(format.date(date)).") }

    var showAtCounter: String { pick("Näytä apteekissa", "Visa på apoteket", "Show at the counter") }
    func counterCardIn(_ inLanguage: String) -> String { pick("Apteekkikortti \(inLanguage)", "Apotekskort \(inLanguage)", "The card \(inLanguage)") }
    func showAtCounterLabel(_ inLanguage: String) -> String { pick("Näytä apteekissa: apteekkikortti \(inLanguage)", "Visa på apoteket: apotekskort \(inLanguage)", "Show at the counter: the card \(inLanguage)") }

    var counterTitle: String { pick("Näytä tämä apteekissa", "Visa det här på apoteket", "Show this at the pharmacy") }
    var counterFormat: String { pick("Reseptin muoto", "Receptets form", "Prescription format") }
    func counterFormatName(_ format: Guidance.Format) -> String {
        switch format {
        case .ePrescription: pick("E-resepti", "E-recept", "E-prescription")
        case .paper: pick("Paperiresepti", "Pappersrecept", "Paper prescription")
        case .doctorSends: pick("Lääkäri lähettää", "Läkaren skickar", "Doctor sends it")
        }
    }
    var counterIfNotFound: String { pick("Jos myyjä ei löydä reseptiä", "Om expediten inte hittar receptet", "If the assistant can't find the prescription") }
    var counterIfRefused: String { pick("Jos myyjä ei hyväksy reseptiä", "Om expediten inte godkänner receptet", "If the assistant won't accept the prescription") }
    var counterUnreviewed: String { pick("Käännös tarkistamatta", "Översättningen är inte granskad", "Unreviewed translation") }
    var counterAwake: String { pick("Näyttö pysyy päällä.", "Skärmen hålls på.", "The screen stays on.") }

    // MARK: When something is in the way

    var retry: String { pick("Yritä uudelleen", "Försök igen", "Try again") }
    var openSettings: String { pick("Avaa Asetukset", "Öppna Inställningar", "Open Settings") }

    func title(of problem: Problem) -> String {
        switch problem {
        case .denied: pick("Sijainti on estetty tältä sovellukselta", "Positionen är blockerad för den här appen", "Location access is off for this app")
        case .unavailable: pick("Laitteesi ei löytänyt sijaintiasi", "Din enhet hittade inte din position", "Your device couldn't find your location")
        case .timeout: pick("Sijainnin haku kestää liian kauan", "Det tar för länge att hitta positionen", "Finding your location is taking too long")
        case .offline: pick("Ei verkkoyhteyttä", "Ingen nätanslutning", "You're offline")
        case .failed: pick("Apteekkien haku ei onnistunut juuri nyt", "Det gick inte att söka apotek just nu", "Couldn't load pharmacies right now")
        case .none: pick("OpenStreetMapissa ei ole apteekkeja 50\(Format.nbsp)kilometrin säteellä", "OpenStreetMap har inga apotek inom 50\(Format.nbsp)kilometer", "No pharmacies within 50\(Format.nbsp)kilometres in OpenStreetMap")
        case .notCovered: pick("\(Brand.name) ei vielä kata tätä maata", "\(Brand.name) omfattar inte det här landet ännu", "\(Brand.name) doesn't cover this country yet")
        }
    }

    func body(of problem: Problem) -> String? {
        switch problem {
        case .denied: pick("Voit sallia sen Asetuksista.", "Du kan tillåta den i Inställningar.", "You can allow it in Settings.")
        case .unavailable: pick("Tarkista, että laitteen sijaintipalvelut ovat päällä.", "Kontrollera att enhetens platstjänster är på.", "Check that location services are on for your device.")
        case .timeout: nil
        case .offline: pick("Yritä uudelleen, kun yhteys palaa. Kadulla apteekin tunnistaa vihreästä valorististä.", "Försök igen när anslutningen kommer tillbaka. På gatan känner du igen ett apotek på det gröna lysande korset.", "Try again when the connection returns. On the street, a pharmacy is the lit green cross.")
        case .failed: pick("Vika on palvelussa, ei laitteessasi. Yritä hetken päästä uudelleen.", "Felet är i tjänsten, inte i din enhet. Försök igen om en stund.", "The fault is in the service, not your device. Try again in a moment.")
        case .none, .notCovered: nil
        }
    }

    // MARK: The footer

    var emergency: String { pick("Hätätilanteessa soita 112", "Ring 112 i en nödsituation", "In an emergency, call 112") }
    var distancesStraight: String { pick("Etäisyydet ovat linnuntietä.", "Avstånden är fågelvägen.", "Distances are straight lines.") }
    var distancesWalking: String { pick("Etäisyydet ovat kävelyreittejä.", "Avstånden är gångrutter.", "Distances are walking routes.") }
    func fetched(_ instant: Int) -> String {
        // A Finnish date ends in a full stop of its own ("22.11."): no second one after it. A Swedish one has none ("22.11").
        pick("Tiedot: OpenStreetMap, haettu \(format.day(of: instant))", "Uppgifter: OpenStreetMap, hämtade \(format.day(of: instant)).", "Data: OpenStreetMap, fetched \(format.day(of: instant)).")
    }
    var osm: String { pick("© OpenStreetMapin tekijät", "© OpenStreetMaps bidragsgivare", "© OpenStreetMap contributors") }
    var privacy: String { pick("Sijaintiasi ei tallenneta.", "Din position sparas inte.", "Your location is not saved.") }
    /// At home the prescription's section is not shown: this brings it up, for a prescription from another country.
    var footerPrescription: String { pick("Resepti toisesta maasta?", "Recept från ett annat land?", "A prescription from another country?") }
    /// The last line on two, on the first window.
    var projectLines: String { pick("Janne Lapin työhakemusprojekti.\nEi Treat Healthin palvelu.", "Ett projekt för en jobbansökan av Janne Lappi.\nInte en tjänst från Treat Health.", "A job application project by Janne Lappi.\nNot affiliated with Treat Health.") }
    var project: String { pick("Janne Lapin työhakemusprojekti. Ei Treat Healthin palvelu.", "Ett projekt för en jobbansökan av Janne Lappi. Inte en tjänst från Treat Health.", "A job application project by Janne Lappi. Not affiliated with Treat Health.") }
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
