import Foundation

/// The prescription guidance (the web's PLAN.md section 8): for a prescription from one
/// country (`home`) at a pharmacy in another (`here`), what the "Resepti kotimaasta?" banner
/// says and what the counter card shows.
///
/// Everything here is read from `Shared/guidance.json`, which the web writes from its
/// `data/countries/` (`npm run guidance`, `scripts/guidance.ts` there): the two answers of every
/// pair, as the web shows them, the sources with their dates, the research trip's line per
/// country, and the card's lines by language with their `reviewed` flag. The app writes no
/// sentence of its own about a pair. Only the card's lines are put together here, the way the
/// web's `data/countries/phrases.ts` puts them together, from the names the web gives.
///
/// `guide(home:here:)` is the web's `guideFor`, and the tests hold it equal to the web's own
/// answers (`Shared/vectors/guidance.json`).
struct Guidance: Decodable, Sendable {
    struct Text: Codable, Equatable, Hashable, Sendable {
        var fi: String
        var sv: String
        var en: String

        func callAsFunction(_ language: Language) -> String {
            switch language {
            case .fi: fi
            case .sv: sv
            case .en: en
            }
        }
    }

    struct Home: Decodable, Sendable {
        var code: String
        /// EU and EEA: the countries the EU's rule on prescriptions from another member state covers.
        var eea: Bool
        var name: Text
        var inCountry: Text
    }

    struct Here: Decodable, Sendable {
        var code: String
        var inCountry: Text
        /// "viroksi" / "in Estonian": the language of the counter card.
        var inLanguage: Text
        /// The counter card's language: a key of `phrases`.
        var language: String
        var doctorSends: Bool?
        /// The research trip's result here, with its sample size, month and city. Made with prescriptions from Finland.
        var field: Text?
    }

    struct Source: Decodable, Sendable {
        var label: Text
        var url: Text
        /// The date the page itself shows, where it shows one.
        var updated: String?
        /// The day it was read for the claim it backs.
        var checked: String
    }

    struct Note: Codable, Equatable, Sendable {
        var text: Text
        var source: String
    }

    /// The card's lines in one language: `data/countries/phrases.ts`.
    struct Phrases: Decodable, Sendable {
        var lang: String
        var reviewed: Bool
        /// "Country", as it stands before the colon.
        var country: String
        var ePrescription: [String]?
        /// Only for a prescription from Finland, in place of the last e-prescription line.
        var finnishId: String?
        var paper: [String]
        var doctorSends: [String]?
        var pharmacist: String
    }

    /// The formats the card offers, in the order it offers them.
    enum Format: String, Codable, CaseIterable, Sendable {
        case ePrescription, paper, doctorSends
    }

    private struct StoredAnswer: Decodable, Sendable {
        var status: String
        var text: Int
        var notes: [Int]
        var sources: [String]
    }

    private struct StoredPair: Decodable, Sendable {
        var e: StoredAnswer
        var p: StoredAnswer
        var card: [Format]?
    }

    /// A home country the list does not have: "XX".
    let other: String
    let homes: [Home]
    /// The list as a reader of each language picks from it.
    let order: [String: [String]]
    let here: [Here]
    let sources: [String: Source]
    /// What a paper prescription has to show to be recognised.
    let required: [Text]
    private let texts: [Text]
    private let notes: [Note]
    private let pairs: [String: [String: StoredPair]]
    let phrases: [String: Phrases]
    /// Each home country's name in each card language, as the web's browser gives it.
    let names: [String: [String: String]]
    /// What a pharmacy's details show by its country (`Details`). Nil with a file from before the web wrote it.
    let details: Details?

    // MARK: The answer for a pair, in the web's shape

    struct Answer: Codable, Equatable, Sendable {
        var status: String
        var text: Text
        var notes: [Note]
        var sources: [String]
    }

    struct Lines: Codable, Equatable, Sendable {
        var local: [String]
        var english: String
    }

    struct Pharmacist: Codable, Equatable, Sendable {
        var local: String
        var english: String
    }

    struct Card: Codable, Equatable, Sendable {
        /// BCP 47 tag of the pharmacy's language.
        var lang: String
        /// False while no native speaker has read the lines: the card says so on its face.
        var reviewed: Bool
        /// Only the formats that make sense for the pair, keyed by `Format`'s raw value.
        var variants: [String: Lines]
        var pharmacist: Pharmacist

        /// The formats offered, in the card's order.
        var formats: [Format] { Format.allCases.filter { variants[$0.rawValue] != nil } }
        func lines(_ format: Format) -> Lines? { variants[format.rawValue] }
        /// Where the pharmacy's language is English, the lines are the English: nothing goes under them.
        var isEnglish: Bool { lang == "en" || lang.hasPrefix("en-") }
    }

    struct Guide: Codable, Equatable, Sendable {
        /// The country the prescription is from: a code of `homes`, or `other`.
        var home: String
        var here: String
        var ePrescription: Answer
        var paper: Answer
        var field: Text?
        var inLanguage: Text
        /// Left out where the card would have nothing to ask for.
        var card: Card?

        /// The notes of both answers, the electronic one's first.
        var allNotes: [Note] { ePrescription.notes + paper.notes }

        /// Every source the two answers and their notes rest on, once each, in the order the web lists them.
        var allSources: [String] {
            var seen = Set<String>()
            return (ePrescription.sources + paper.sources + allNotes.map(\.source)).filter { seen.insert($0).inserted }
        }
    }

    // MARK: Reading

    /// The app's copy, from its bundle. Nil only if the file is missing or unreadable, and then no banner is shown.
    static let bundled: Guidance? = {
        guard let url = Bundle.main.url(forResource: "guidance", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Guidance.self, from: data)
    }()

    func homeEntry(_ code: String?) -> Home? { homes.first { $0.code == code } }
    func hereEntry(_ code: String?) -> Here? { here.first { $0.code == code } }

    /// A country code as the list takes it: one it has, `other` for any other country, nil for what is no country.
    func homeCode(_ code: String?) -> String? {
        guard let code, code.count == 2, code.allSatisfy({ $0.isASCII && $0.isUppercase }) else { return nil }
        return homeEntry(code)?.code ?? other
    }

    /// The home countries in the order a reader of `language` picks from.
    func homesInOrder(_ language: Language) -> [Home] {
        (order[language.rawValue] ?? homes.map(\.code)).compactMap(homeEntry)
    }

    /// The guidance for a prescription from `home` at a pharmacy in `here`: the web's `guideFor`.
    /// Nil at home, in a country the app does not cover, and while the home country is not known.
    func guide(home: String?, here hereCode: String?) -> Guide? {
        guard let place = hereEntry(hereCode), let home, home != place.code else { return nil }
        let known = homeEntry(home)
        let code = known?.code ?? other
        guard let pair = pairs[code]?[place.code] else { return nil }
        return Guide(
            home: code,
            here: place.code,
            ePrescription: answer(pair.e),
            paper: answer(pair.p),
            field: place.field,
            inLanguage: place.inLanguage,
            card: pair.card.flatMap { card(place.language, formats: $0, home: known) }
        )
    }

    private func answer(_ stored: StoredAnswer) -> Answer {
        Answer(status: stored.status, text: texts[stored.text], notes: stored.notes.map { notes[$0] }, sources: stored.sources)
    }

    /// The card for one pair: the lines in the pharmacy's language, and the same in English under them.
    private func card(_ key: String, formats: [Format], home: Home?) -> Card? {
        guard let language = phrases[key], let english = phrases["en"] else { return nil }
        var variants: [String: Lines] = [:]
        for format in formats {
            if let local = lines(language, key: key, format, home: home), let en = lines(english, key: "en", format, home: home) {
                variants[format.rawValue] = Lines(local: local, english: en.joined(separator: " "))
            }
        }
        return Card(lang: language.lang, reviewed: language.reviewed, variants: variants, pharmacist: Pharmacist(local: language.pharmacist, english: english.pharmacist))
    }

    /// One format's lines in one language. The home country stands by itself after a colon: "Riik: Soome."
    private func lines(_ language: Phrases, key: String, _ format: Format, home: Home?) -> [String]? {
        let from = home.flatMap { names[key]?[$0.code] }.map { "\(language.country): \($0)." }
        switch format {
        case .ePrescription:
            guard let lines = language.ePrescription, lines.count == 3 else { return nil }
            let id = home?.code == "FI" ? (language.finnishId ?? lines[2]) : lines[2]
            return [lines[0], [lines[1], from].compactMap { $0 }.joined(separator: " "), id]
        case .paper:
            guard language.paper.count == 3 else { return nil }
            return [home?.eea == true ? language.paper[0] : language.paper[1], [from, language.paper[2]].compactMap { $0 }.joined(separator: " ")]
        case .doctorSends:
            return language.doctorSends
        }
    }
}

/// Where the prescription is from, when nobody has said: the device's region. Nobody is asked:
/// the banner shows the guess in a control that changes it. A country picked there is kept on
/// the device (`UserDefaults`, as the web keeps it in the browser), and is never sent anywhere.
enum HomeCountry {
    static let key = "home-country"

    /// The device's region as a two-letter code, "FI", or nil when it names none.
    static var deviceRegion: String? {
        Locale.current.region?.identifier
    }

    /// The home country: the one picked, else the device's region, each as the list takes it.
    static func resolve(picked: String?, region: String?, in guidance: Guidance) -> String? {
        if let picked, let code = guidance.homeCode(picked) { return code }
        return guidance.homeCode(region)
    }
}
