import Foundation
import Testing
@testable import Auki

/// What a pharmacy's details show by its country: the medicine hand-off, the duty lookup and
/// the doctor's email line, read from the web's export, with the web's own rules.
struct DetailsTests {
    /// The export as the app ships it: `Shared/guidance.json`, in the app's bundle.
    let details: Details

    init() throws {
        details = try #require(Guidance.bundled?.details, "Shared/guidance.json has no details: it is from before the web wrote them")
    }

    // MARK: The medicine hand-off, the same in both apps (Shared/vectors/medicine.json)

    struct MedicineVectors: Decodable {
        struct Name: Decodable {
            var typed: String
            var text: String?
        }

        struct Handoff: Decodable {
            var country: String
            var typed: String?
            var url: String
            var withMedicine: Bool
        }

        var text: [Name]
        var handoffs: [Handoff]
    }

    @Test func theNameGoesIntoALinkAsTheWebPutsIt() throws {
        let vectors = try Vectors.load(MedicineVectors.self, from: "medicine")
        #expect(vectors.text.count >= 15)
        for entry in vectors.text {
            #expect(Details.Medicine.text(entry.typed, maxLength: details.medicine.maxLength) == entry.text, "typed: \(entry.typed.debugDescription)")
        }
    }

    @Test func everyProvidersLinkIsTheOneTheWebOpensForTheSameName() throws {
        let vectors = try Vectors.load(MedicineVectors.self, from: "medicine")
        // Every live provider of the web is in the export, and no other.
        #expect(Set(vectors.handoffs.map(\.country)) == Set(details.medicine.providers.keys))
        for entry in vectors.handoffs {
            let provider = try #require(details.provider(for: entry.country))
            let handoff = provider.handoff(typed: entry.typed, maxLength: details.medicine.maxLength)
            #expect(handoff.url == entry.url, "\(entry.country), typed: \((entry.typed ?? "nil").debugDescription)")
            #expect(handoff.withMedicine == entry.withMedicine)
            // The link leads to the provider's own site and nowhere else.
            let host = try #require(URL(string: handoff.url)?.host)
            #expect(provider.hosts.contains(host), "\(handoff.url)")
        }
    }

    @Test func theNameIsInNoLinkOfAServiceThatTakesNone() throws {
        for (country, provider) in details.medicine.providers where !provider.takesMedicine {
            let handoff = provider.handoff(typed: "Burana")
            #expect(!handoff.withMedicine)
            #expect(handoff.url == provider.link.plain, "\(country)")
            #expect(!handoff.url.contains("Burana"))
        }
        // Finland's takes it, in the one parameter its own search uses.
        let finland = try #require(details.provider(for: "FI"))
        #expect(finland.handoff(typed: "Pänädöl forte").url == "https://www.apteekki.fi/laakehaku.html?ehto=P%C3%A4n%C3%A4d%C3%B6l%20forte")
        #expect(finland.handoff(typed: "  ").url == "https://www.apteekki.fi/laakehaku.html")
        #expect(finland.texts.steps != nil)
    }

    @Test func aCountryWithoutAStockSearchOffersNothing() {
        // Sweden's Fass waits for an agreement on the web, Denmark's lookup is behind its e-ID: neither is here.
        #expect(details.provider(for: "SE") == nil)
        #expect(details.provider(for: "DK") == nil)
        #expect(details.provider(for: nil) == nil)
        #expect(Set(details.medicine.providers.keys) == ["FI", "DE", "AT", "NO", "IS"])
    }

    @Test func theTextsOfTheHandOffAreTheWebsWithTheirSlots() throws {
        let texts = details.medicine.texts
        #expect(texts.title.fi == "Tarkista lääkkeen saatavuus")
        #expect(texts.sent.fi.contains("{site}"))
        #expect(texts.confirmCall.en.contains("{phone}"))
        #expect(texts.sent.fi.filling(["site": "apteekki.fi"]) == "Nimi siirtyy laitteeltasi suoraan sivustolle apteekki.fi, kun avaat linkin. Sitä ei lähetetä tämän sovelluksen palvelimelle eikä tallenneta.")
        let austria = try #require(details.provider(for: "AT"))
        #expect(austria.channel == "app")
        #expect(austria.texts.note?.fi.contains("{date}") == true)
        #expect(texts.coverage[austria.coverage ?? ""]?.fi == "Mukana ovat useimmat apteekit, eivät kaikki.")
    }

    // MARK: The pharmacy on duty

    @Test func theDutyLookupShowsWherePharmaciesTakeTurnsAndThisOneIsNotOpen() throws {
        let closed = HoursStatus.closed(opens: nil)
        let germany = try #require(details.duty(for: "DE", status: closed))
        #expect(germany.lookup?.site == "aponet.de")
        #expect(germany.phone?.tel == "08000022833")
        #expect(germany.door == true)
        // Hours that are missing or can't be read: the one on duty may be this one or another.
        #expect(details.duty(for: "DE", status: .missing) != nil)
        #expect(details.duty(for: "DE", status: .uncertain(raw: "Mo-Fr")) != nil)
        // Open by its hours: nothing to add.
        #expect(details.duty(for: "DE", status: .open(closes: 0)) == nil)
        #expect(details.duty(for: "DE", status: .open24) == nil)
        // Finland has no entry, and Denmark's is not one where pharmacies take turns.
        #expect(details.duty(for: "FI", status: closed) == nil)
        #expect(details.duty.countries["DK"] != nil)
        #expect(details.duty(for: "DK", status: closed) == nil)
        #expect(details.duty(for: nil, status: closed) == nil)
        // Greece has no lookup to open: its door note stands in.
        let greece = try #require(details.duty(for: "GR", status: closed))
        #expect(greece.lookup == nil)
        #expect(greece.door == true)
        #expect(details.duty.texts.why.fi.filling(["country": "Saksa"]) == "Saksa: apteekit päivystävät vuorotellen, kun muut ovat kiinni. Vuoro ei näy näissä aukioloajoissa.")
        #expect(details.duty.texts.call.en.filling(["number": "3237"]) == "Call 3237")
    }

    // MARK: A doctor can email the prescription here (the web's doctorEmailOf, and its cases)

    @Test func theDoctorsEmailLineShowsOnlyAbroadWhereTheTripSawItWorkAndThePharmacyHasAnAddress() throws {
        let line = try #require(details.doctorEmail(country: "DE", email: "info@apotheke.example", home: "FI"))
        #expect(line.address == "info@apotheke.example")
        #expect(line.field.fi.hasPrefix("Kokeiltu Münchenissä 11/2026"))
        // At home the line has nothing to say, and without a known home country neither.
        #expect(details.doctorEmail(country: "DE", email: "info@apotheke.example", home: "DE") == nil)
        #expect(details.doctorEmail(country: "DE", email: "info@apotheke.example", home: nil) == nil)
        // A prescription from outside the list is from another country too.
        #expect(details.doctorEmail(country: "DE", email: "info@apotheke.example", home: "XX") != nil)
        // No address, or one a link can't carry: no line.
        #expect(details.doctorEmail(country: "DE", email: nil, home: "FI") == nil)
        #expect(details.doctorEmail(country: "DE", email: "not an address", home: "FI") == nil)
        // Not in Denmark, Norway or Sweden, nor in Finland.
        for country in ["DK", "NO", "SE", "FI"] {
            #expect(details.doctorEmail(country: country, email: "a@b.example", home: "DE") == nil, "\(country)")
        }
        #expect(Set(details.doctorEmail.countries.keys) == ["HR", "PT", "DE", "AT", "CH", "IT", "SI", "SK"])
        #expect(details.doctorEmail.texts.sends.fi == "Lääkäri voi lähettää reseptin tähän apteekkiin sähköpostilla, jos apteekki hyväksyy sen.")
        #expect(details.doctorEmail.texts.field.fi == "Suomalaisella reseptillä.")
    }
}
