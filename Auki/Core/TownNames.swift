import Foundation

/// Town names in the language of the app: the web's `lib/exonyms.ts`. OpenStreetMap writes
/// addr:city in the local language ("Rīga", "København K"); in Finnish it is "Riika", in English
/// "Riga". Only the larger towns of the covered countries that have an established name there;
/// everything else keeps OpenStreetMap's spelling.
enum TownNames {
    private static let exonyms: [String: [Language: String]] = [
        // Estonia
        "Tallinn": [.fi: "Tallinna"],
        "Tartu": [.fi: "Tartto"],
        // Latvia
        "Rīga": [.fi: "Riika", .en: "Riga"],
        // Lithuania
        "Vilnius": [.fi: "Vilna"],
        // Poland
        "Warszawa": [.fi: "Varsova", .en: "Warsaw"],
        "Kraków": [.fi: "Krakova"],
        // Czechia
        "Praha": [.en: "Prague"],
        // Germany
        "Berlin": [.fi: "Berliini"],
        "Hamburg": [.fi: "Hampuri"],
        "München": [.en: "Munich"],
        "Köln": [.en: "Cologne"],
        "Nürnberg": [.en: "Nuremberg"],
        "Hannover": [.en: "Hanover"],
        "Lübeck": [.fi: "Lyypekki"],
        // Denmark
        "København": [.fi: "Kööpenhamina", .en: "Copenhagen"],
        // Sweden
        "Stockholm": [.fi: "Tukholma"],
        "Göteborg": [.en: "Gothenburg"],
        "Luleå": [.fi: "Luulaja"],
        "Umeå": [.fi: "Uumaja"],
        "Haparanda": [.fi: "Haaparanta"],
        // Portugal
        "Lisboa": [.fi: "Lissabon", .en: "Lisbon"],
        // Spain
        "Sevilla": [.en: "Seville"],
        "València": [.fi: "Valencia", .en: "Valencia"],
        // Finland
        "Mariehamn": [.fi: "Maarianhamina"],
        // Belgium: Brussels is written in French, in Dutch or in both
        "Bruxelles": [.fi: "Bryssel", .en: "Brussels"],
        "Brussel": [.fi: "Bryssel", .en: "Brussels"],
        "Antwerpen": [.en: "Antwerp"],
        "Gent": [.en: "Ghent"],
        "Brugge": [.en: "Bruges"],
        "Oostende": [.en: "Ostend"],
        // Bulgaria
        "София": [.fi: "Sofia", .en: "Sofia"],
        "Пловдив": [.fi: "Plovdiv", .en: "Plovdiv"],
        "Варна": [.fi: "Varna", .en: "Varna"],
        "Бургас": [.fi: "Burgas", .en: "Burgas"],
        // Cyprus
        "Λευκωσία": [.fi: "Nikosia", .en: "Nicosia"],
        "Λεμεσός": [.fi: "Limassol", .en: "Limassol"],
        "Λάρνακα": [.fi: "Larnaka", .en: "Larnaca"],
        "Πάφος": [.fi: "Pafos", .en: "Paphos"],
        // France
        "Paris": [.fi: "Pariisi"],
        "Nice": [.fi: "Nizza"],
        "Dunkerque": [.en: "Dunkirk"],
        // Ireland, where an address is in Irish
        "Baile Átha Cliath": [.fi: "Dublin", .en: "Dublin"],
        "Corcaigh": [.fi: "Cork", .en: "Cork"],
        "Luimneach": [.fi: "Limerick", .en: "Limerick"],
        "Gaillimh": [.fi: "Galway", .en: "Galway"],
        // Luxembourg
        "Luxembourg": [.fi: "Luxemburg"],
        "Lëtzebuerg": [.fi: "Luxemburg", .en: "Luxembourg"],
        // The Netherlands: The Hague has two names of its own
        "Den Haag": [.fi: "Haag", .en: "The Hague"],
        "'s-Gravenhage": [.fi: "Haag", .en: "The Hague"],
        // Romania
        "București": [.fi: "Bukarest", .en: "Bucharest"],
        // Iceland
        "Reykjavík": [.fi: "Reykjavik", .en: "Reykjavik"],
    ]

    /// Mappers also write "Riga" and "RĪGA": compared without case and combining marks.
    private static func fold(_ name: String) -> String {
        let bare = name.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
            switch $0.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark: false
            default: true
            }
        }
        return String(String.UnicodeScalarView(bare)).lowercased().trimmingCharacters(in: .whitespaces)
    }

    private static let table: [String: [Language: String]] = Dictionary(exonyms.map { (fold($0.key), $0.value) }, uniquingKeysWith: { first, _ in first })

    /// The town in the app's language when it has an established name there, otherwise as it is written.
    static func name(_ town: String, in language: Language) -> String {
        // Danish addresses carry the postal district: "København K", "København SV".
        let district = town.replacing(/\s(?:[CKMNSVØ]|[NS][VØ])$/, with: "")
        return (table[fold(town)] ?? table[fold(district)])?[language] ?? town
    }
}
