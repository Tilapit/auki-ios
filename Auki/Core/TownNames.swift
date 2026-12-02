import Foundation

/// Town names in the language of the app: the web's `lib/exonyms.ts`. OpenStreetMap writes
/// addr:city in the local language ("Rīga", "København K"); in Finnish it is "Riika", in Swedish
/// and in English "Riga". Only the larger towns of the covered countries that have an established
/// name there, and in Swedish the Swedish names of Finland's towns ("Helsingfors", "Åbo");
/// everything else keeps OpenStreetMap's spelling.
enum TownNames {
    private static let exonyms: [String: [Language: String]] = [
        // Estonia
        "Tallinn": [.fi: "Tallinna"],
        "Tartu": [.fi: "Tartto"],
        // Latvia
        "Rīga": [.fi: "Riika", .sv: "Riga", .en: "Riga"],
        // Lithuania
        "Vilnius": [.fi: "Vilna"],
        // Poland
        "Warszawa": [.fi: "Varsova", .en: "Warsaw"],
        "Kraków": [.fi: "Krakova"],
        // Czechia
        "Praha": [.sv: "Prag", .en: "Prague"],
        // Germany
        "Berlin": [.fi: "Berliini"],
        "Hamburg": [.fi: "Hampuri"],
        "München": [.en: "Munich"],
        "Köln": [.en: "Cologne"],
        "Nürnberg": [.en: "Nuremberg"],
        "Hannover": [.en: "Hanover"],
        "Lübeck": [.fi: "Lyypekki"],
        // Denmark
        "København": [.fi: "Kööpenhamina", .sv: "Köpenhamn", .en: "Copenhagen"],
        // Sweden
        "Stockholm": [.fi: "Tukholma"],
        "Göteborg": [.en: "Gothenburg"],
        "Luleå": [.fi: "Luulaja"],
        "Umeå": [.fi: "Uumaja"],
        "Haparanda": [.fi: "Haaparanta"],
        // Portugal
        "Lisboa": [.fi: "Lissabon", .sv: "Lissabon", .en: "Lisbon"],
        // Spain
        "Sevilla": [.en: "Seville"],
        "València": [.fi: "Valencia", .sv: "Valencia", .en: "Valencia"],
        // Finland
        "Mariehamn": [.fi: "Maarianhamina"],
        // Finland's bilingual towns and the larger towns with a Swedish name: OpenStreetMap writes addr:city in Finnish there, and the Swedish UI says it in Swedish.
        "Helsinki": [.sv: "Helsingfors"],
        "Espoo": [.sv: "Esbo"],
        "Vantaa": [.sv: "Vanda"],
        "Kauniainen": [.sv: "Grankulla"],
        "Turku": [.sv: "Åbo"],
        "Tampere": [.sv: "Tammerfors"],
        "Oulu": [.sv: "Uleåborg"],
        "Pori": [.sv: "Björneborg"],
        "Vaasa": [.sv: "Vasa"],
        "Porvoo": [.sv: "Borgå"],
        "Lahti": [.sv: "Lahtis"],
        "Hämeenlinna": [.sv: "Tavastehus"],
        "Lappeenranta": [.sv: "Villmanstrand"],
        "Kokkola": [.sv: "Karleby"],
        "Pietarsaari": [.sv: "Jakobstad"],
        "Raasepori": [.sv: "Raseborg"],
        "Tammisaari": [.sv: "Ekenäs"],
        "Karjaa": [.sv: "Karis"],
        "Hanko": [.sv: "Hangö"],
        "Loviisa": [.sv: "Lovisa"],
        "Kirkkonummi": [.sv: "Kyrkslätt"],
        "Sipoo": [.sv: "Sibbo"],
        "Parainen": [.sv: "Pargas"],
        "Naantali": [.sv: "Nådendal"],
        "Kaarina": [.sv: "S:t Karins"],
        "Raisio": [.sv: "Reso"],
        "Rauma": [.sv: "Raumo"],
        "Uusikaupunki": [.sv: "Nystad"],
        "Savonlinna": [.sv: "Nyslott"],
        "Mikkeli": [.sv: "S:t Michel"],
        "Kajaani": [.sv: "Kajana"],
        "Tornio": [.sv: "Torneå"],
        "Raahe": [.sv: "Brahestad"],
        "Hamina": [.sv: "Fredrikshamn"],
        "Lohja": [.sv: "Lojo"],
        "Järvenpää": [.sv: "Träskända"],
        "Kerava": [.sv: "Kervo"],
        "Tuusula": [.sv: "Tusby"],
        "Hyvinkää": [.sv: "Hyvinge"],
        "Inkoo": [.sv: "Ingå"],
        "Siuntio": [.sv: "Sjundeå"],
        "Kristiinankaupunki": [.sv: "Kristinestad"],
        "Uusikaarlepyy": [.sv: "Nykarleby"],
        "Närpiö": [.sv: "Närpes"],
        "Kaskinen": [.sv: "Kaskö"],
        "Kemiönsaari": [.sv: "Kimitoön"],
        "Iisalmi": [.sv: "Idensalmi"],
        // Belgium: Brussels is written in French, in Dutch or in both
        "Bruxelles": [.fi: "Bryssel", .sv: "Bryssel", .en: "Brussels"],
        "Brussel": [.fi: "Bryssel", .sv: "Bryssel", .en: "Brussels"],
        "Antwerpen": [.en: "Antwerp"],
        "Gent": [.en: "Ghent"],
        "Brugge": [.sv: "Brygge", .en: "Bruges"],
        "Oostende": [.en: "Ostend"],
        // Bulgaria
        "София": [.fi: "Sofia", .sv: "Sofia", .en: "Sofia"],
        "Пловдив": [.fi: "Plovdiv", .sv: "Plovdiv", .en: "Plovdiv"],
        "Варна": [.fi: "Varna", .sv: "Varna", .en: "Varna"],
        "Бургас": [.fi: "Burgas", .sv: "Burgas", .en: "Burgas"],
        // Cyprus
        "Λευκωσία": [.fi: "Nikosia", .sv: "Nicosia", .en: "Nicosia"],
        "Λεμεσός": [.fi: "Limassol", .sv: "Limassol", .en: "Limassol"],
        "Λάρνακα": [.fi: "Larnaka", .sv: "Larnaca", .en: "Larnaca"],
        "Πάφος": [.fi: "Pafos", .sv: "Pafos", .en: "Paphos"],
        // France
        "Paris": [.fi: "Pariisi"],
        "Nice": [.fi: "Nizza"],
        "Dunkerque": [.en: "Dunkirk"],
        // Ireland, where an address is in Irish
        "Baile Átha Cliath": [.fi: "Dublin", .sv: "Dublin", .en: "Dublin"],
        "Corcaigh": [.fi: "Cork", .sv: "Cork", .en: "Cork"],
        "Luimneach": [.fi: "Limerick", .sv: "Limerick", .en: "Limerick"],
        "Gaillimh": [.fi: "Galway", .sv: "Galway", .en: "Galway"],
        // Luxembourg
        "Luxembourg": [.fi: "Luxemburg", .sv: "Luxemburg"],
        "Lëtzebuerg": [.fi: "Luxemburg", .sv: "Luxemburg", .en: "Luxembourg"],
        // The Netherlands: The Hague has two names of its own
        "Den Haag": [.fi: "Haag", .sv: "Haag", .en: "The Hague"],
        "'s-Gravenhage": [.fi: "Haag", .sv: "Haag", .en: "The Hague"],
        // Romania
        "București": [.fi: "Bukarest", .sv: "Bukarest", .en: "Bucharest"],
        // Iceland
        "Reykjavík": [.fi: "Reykjavik", .sv: "Reykjavik", .en: "Reykjavik"],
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
