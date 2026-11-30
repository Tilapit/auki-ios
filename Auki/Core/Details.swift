import Foundation

/// What a pharmacy's details show beyond what OpenStreetMap knows of it, by the pharmacy's
/// country: where to check whether a medicine is in stock, where the pharmacy on duty is found,
/// and that a doctor can email a prescription there.
///
/// All of it is the web's, data and words: the `details` of `Shared/guidance.json`, which the
/// web writes from its `lib/stock/providers.ts`, `data/countries/duty.ts` and
/// `data/countries/here.ts` (`npm run guidance`). The app writes no sentence of its own here,
/// and a country without an entry gets nothing. The rules are the web's too: `medicineText` and
/// the hand-off of `lib/stock/provider.ts`, `doctorEmailOf` of `lib/doctorEmail.ts`.
///
/// A medicine's name is health information. It is typed on the phone and leaves it only in the
/// link the user opens, to the service the link names. Nothing here sends it anywhere else,
/// keeps it or logs it.
struct Details: Decodable, Sendable {
    typealias Text = Guidance.Text

    var medicine: Medicine
    var duty: Duty
    var doctorEmail: DoctorEmail

    // MARK: Medicine availability

    struct Medicine: Decodable, Sendable {
        struct Texts: Decodable, Sendable {
            var title: Text
            var short: Text
            var label: Text
            /// Under the link, when its address carries the name. "{site}" is the host.
            var sent: Text
            var nothingSent: Text
            var confirm: Text
            /// "{phone}" is a call link.
            var confirmCall: Text
            /// By `Provider.coverage`: "most", "some", "chain".
            var coverage: [String: Text]
        }

        /// Where a hand-off leads: the plain address, and the search page with its parameter where the service takes a name.
        struct Link: Decodable, Equatable, Sendable {
            var plain: String
            var search: String?
            var parameter: String?
        }

        /// From the link's landing page to this pharmacy's stock, in the site's own words.
        struct Steps: Decodable, Sendable {
            var lead: Text
            var pick: Text
            var press: Text
            var find: Text
        }

        struct ServiceTexts: Decodable, Sendable {
            /// The host, as the address bar will show it.
            var site: Text
            var intro: Text
            /// What else to know before leaving; "{date}" is the day the provider was checked.
            var note: Text?
            /// What the service's search goes by.
            var hint: Text?
            var open: Text
            var steps: Steps?
            /// The site's own words that the steps name: "price", "button", "column", "yes", "no".
            var words: [String: Text]?
        }

        struct Provider: Decodable, Sendable {
            var id: String
            /// Every host a hand-off of this provider may lead to.
            var hosts: [String]
            /// "web", or "app" when the lookup lives in the operator's app and the link leads to the page that offers it.
            var channel: String
            var coverage: String?
            /// Whether the service's address can carry a medicine's name. The field is offered only then.
            var takesMedicine: Bool
            var link: Link
            var checked: String
            var texts: ServiceTexts

            /// The address to open, and whether it carries the name: the search page with the name
            /// in it where there is a name and the page takes one, else the plain address.
            func handoff(typed: String?, maxLength: Int = 80) -> (url: String, withMedicine: Bool) {
                if let search = link.search, let parameter = link.parameter, let name = Medicine.text(typed, maxLength: maxLength) {
                    return ("\(search)?\(parameter)=\(Medicine.encoded(name))", true)
                }
                return (link.plain, false)
            }
        }

        /// The longest name passed on.
        var maxLength: Int
        var texts: Texts
        /// By the pharmacy's country.
        var providers: [String: Provider]

        /// What JavaScript's `\s` and `trim` count as white space.
        private static func isSpace(_ scalar: Unicode.Scalar) -> Bool {
            switch scalar.value {
            case 0x09...0x0D, 0x20, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: true
            default: false
            }
        }

        /// The name as it goes into a link, the web's `medicineText`: control characters to
        /// spaces, white space collapsed, trimmed, cut to a length (counted as the web counts
        /// it, in UTF-16 units) and trimmed again. Nil when nothing is left. Never lower-cased,
        /// corrected or looked up: what was typed is what the service gets.
        static func text(_ raw: String?, maxLength: Int = 80) -> String? {
            guard let raw else { return nil }
            var collapsed = String.UnicodeScalarView()
            var pendingSpace = false
            for scalar in raw.unicodeScalars {
                if scalar.value <= 0x1F || scalar.value == 0x7F || isSpace(scalar) {
                    pendingSpace = !collapsed.isEmpty
                } else {
                    if pendingSpace { collapsed.append(" ") }
                    pendingSpace = false
                    collapsed.append(scalar)
                }
            }
            var units = Array(String(collapsed).utf16.prefix(maxLength))
            // A cut through the middle of a character leaves half of it: dropped, not sent.
            if let last = units.last, (0xD800...0xDBFF).contains(last) { units.removeLast() }
            var cut = String(decoding: units, as: UTF16.self)
            while cut.last == " " { cut.removeLast() }
            return cut.isEmpty ? nil : cut
        }

        /// What `encodeURIComponent` leaves as it is.
        private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")

        /// As a browser writes a value into an address: the web's `encodeURIComponent`.
        static func encoded(_ text: String) -> String {
            text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
        }
    }

    /// The stock search of a pharmacy's country. Nil where there is none to hand over to.
    func provider(for country: String?) -> Medicine.Provider? {
        country.flatMap { medicine.providers[$0] }
    }

    // MARK: The pharmacy on duty

    struct Duty: Decodable, Sendable {
        struct Texts: Decodable, Sendable {
            var title: Text
            /// "{country}: apteekit päivystävät vuorotellen, …"
            var why: Text
            var find: Text
            var regions: Text
            /// "Soita {number}"
            var call: Text
            var callSub: Text
            var turns: Text
            var door: Text
            /// "Lähde: {by}, luettu {checked}."
            var source: Text
        }

        struct Lookup: Decodable, Sendable {
            var url: Text
            /// The address as the app shows it: "aponet.de".
            var site: String
            /// "country": one search for the whole country. "regions": a page that leads to each region's own list.
            var covers: String
        }

        struct Phone: Decodable, Sendable {
            var tel: String
            var shown: String
            var price: Text?
        }

        struct Source: Decodable, Sendable {
            var by: Text
            var url: String
            var updated: String?
            var checked: String
        }

        struct Country: Decodable, Sendable {
            /// "rotating": pharmacies take turns, so the one that is open depends on the day.
            /// "fixed" and "none": nothing more to show.
            var kind: String
            var lookup: Lookup?
            var phone: Phone?
            /// A closed pharmacy posts the one on duty at its door.
            var door: Bool?
            var source: Source

            var rotates: Bool { kind == "rotating" }
        }

        var texts: Texts
        var countries: [String: Country]
    }

    /// The duty lookup a pharmacy's details show: where pharmacies take turns out of hours and
    /// this one is not open by its hours, so that the one on duty may be another. Nil elsewhere.
    func duty(for country: String?, status: HoursStatus) -> Duty.Country? {
        guard let country, let entry = duty.countries[country], entry.rotates, !status.isOpen else { return nil }
        return entry
    }

    // MARK: A doctor can email the prescription here

    struct DoctorEmail: Decodable, Sendable {
        struct Texts: Decodable, Sendable {
            var sends: Text
            var copy: Text
            var copyLabel: Text
            var copied: Text
            /// The label every line of the research trip stands under: "Suomalaisella reseptillä."
            var field: Text
        }

        var texts: Texts
        /// The research trip's result for a prescription emailed to a pharmacy, by the pharmacy's country.
        var countries: [String: Text]
    }

    /// The doctor's email line of a pharmacy, the web's `doctorEmailOf`: the address to copy and
    /// the trip's result, where three things meet. The pharmacy's country is one where the trip
    /// has a result for an emailed prescription; the prescription is from another country, and
    /// that country is known (`home`); and OpenStreetMap has the pharmacy's email as an address a
    /// link can carry. Nil elsewhere: at home the line has nothing to say.
    func doctorEmail(country: String?, email: String?, home: String?) -> (address: String, field: Text)? {
        guard let country, let field = doctorEmail.countries[country], let email else { return nil }
        guard let home, home != country, let address = Handoff.emailAddress(email) else { return nil }
        return (address, field)
    }
}

extension String {
    /// A text of the shared export with its slots filled: "{site}" and the like.
    func filling(_ slots: [String: String]) -> String {
        slots.reduce(self) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }
}
