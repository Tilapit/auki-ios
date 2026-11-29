import Foundation
import Testing
@testable import Auki

/// The prescription guidance: the "Resepti kotimaasta?" banner and the counter card.
///
/// `tests/vectors/guidance.json` holds the web's own answers (`guideFor` in its
/// `data/countries/index.ts`) for 160 pairs of countries. The app reads its answers from the
/// file in its bundle, `Shared/guidance.json`, which the web writes from the same data, and
/// must give exactly the web's for every pair: the two sentences in both languages, their
/// statuses, notes and sources, the research trip's line, and the card's lines word for word.
struct GuidanceTests {
    struct File: Decodable {
        var cases: [Case]
    }

    struct Case: Decodable {
        var home: String?
        var here: String?
        var guide: Guidance.Guide?
    }

    private func bundled() throws -> Guidance {
        try #require(Guidance.bundled, "Shared/guidance.json is not in the app's bundle, or can't be read")
    }

    @Test func bothAppsGiveTheSameAnswerForEveryPairOfTheVectors() throws {
        let guidance = try bundled()
        let file = try Vectors.load(File.self, from: "guidance")
        #expect(file.cases.count == 160)
        for entry in file.cases {
            let answer = guidance.guide(home: entry.home, here: entry.here)
            #expect(answer == entry.guide, "\(entry.home ?? "no home") → \(entry.here ?? "no country")")
        }
    }

    @Test func theVectorsCoverWhatTheBannerAndTheCardCanShow() throws {
        let guides = try Vectors.load(File.self, from: "guidance").cases.compactMap(\.guide)
        let cards = guides.compactMap(\.card)
        #expect(Set(cards.flatMap(\.formats)) == Set(Guidance.Format.allCases))
        #expect(cards.contains { $0.reviewed } && cards.contains { !$0.reviewed })
        #expect(guides.contains { $0.card == nil })
        #expect(guides.contains { $0.field != nil })
        #expect(guides.contains { $0.home == "XX" })
    }

    @Test func nothingIsSaidAtHomeOutsideTheCoverageOrWithoutAHomeCountry() throws {
        let guidance = try bundled()
        #expect(guidance.guide(home: "FI", here: "FI") == nil)
        #expect(guidance.guide(home: "FI", here: "US") == nil)
        #expect(guidance.guide(home: nil, here: "EE") == nil)
        #expect(guidance.guide(home: "FI", here: nil) == nil)
    }

    @Test func aCountryTheListDoesNotHaveIsAnsweredAsOneOutsideIt() throws {
        let guidance = try bundled()
        let guide = try #require(guidance.guide(home: "US", here: "FI"))
        #expect(guide.home == "XX")
        #expect(guide.paper.text.en == "A prescription written outside the EU, the EEA and Switzerland is not accepted in Finland.")
        #expect(guidance.guide(home: "US", here: "EE") == guidance.guide(home: "XX", here: "EE"))
    }

    @Test func theCardForAFinnishPrescriptionInEstonia() throws {
        let guidance = try bundled()
        let guide = try #require(guidance.guide(home: "FI", here: "EE"))
        #expect(guide.ePrescription.text.fi == "Suomessa kirjoitettu sähköinen resepti käy Virossa.")
        #expect(guide.field?.en.hasPrefix("Tried in Tallinn, 11/2026") == true)
        let card = try #require(guide.card)
        #expect(card.lang == "et")
        #expect(card.reviewed == false)
        #expect(card.formats == [.ePrescription, .paper])
        let lines = try #require(card.lines(.ePrescription))
        #expect(lines.local[1] == "Palun otsige see piiriülese digiretsepti süsteemist. Riik: Soome.")
        // From Finland, the last line says what the "insurance number" is.
        #expect(lines.local[2].contains("Soome isikukood"))
        #expect(lines.english.hasSuffix("If the system asks for an insurance number, it is my Finnish personal identity code. It is on my passport’s data page."))
    }

    @Test func everySourceHasTheDayItWasReadAndEveryLanguageOfTheCardAReviewedFlag() throws {
        let guidance = try bundled()
        #expect(!guidance.sources.isEmpty)
        for source in guidance.sources.values {
            #expect(source.checked.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil)
        }
        #expect(guidance.phrases["en"]?.reviewed == true)
        #expect(guidance.phrases["fi"]?.reviewed == true)
        #expect(guidance.phrases.values.contains { !$0.reviewed })
    }

    @Test func theListIsInTheReadersOwnOrder() throws {
        let guidance = try bundled()
        let finnish = guidance.homesInOrder(.fi).map(\.code)
        let english = guidance.homesInOrder(.en).map(\.code)
        #expect(finnish.count == guidance.homes.count)
        #expect(finnish.first == "NL")
        #expect(english.first == "AT")
        #expect(Set(finnish) == Set(english))
    }

    // MARK: The home country

    @Test func theHomeCountryIsTheDevicesRegionUntilOneIsPicked() throws {
        let guidance = try bundled()
        #expect(HomeCountry.resolve(picked: nil, region: "DE", in: guidance) == "DE")
        #expect(HomeCountry.resolve(picked: "EE", region: "DE", in: guidance) == "EE")
        #expect(HomeCountry.resolve(picked: "XX", region: "DE", in: guidance) == "XX")
    }

    @Test func aRegionOutsideTheListIsAnotherCountryAndNoRegionIsNone() throws {
        let guidance = try bundled()
        #expect(HomeCountry.resolve(picked: nil, region: "US", in: guidance) == "XX")
        #expect(HomeCountry.resolve(picked: nil, region: nil, in: guidance) == nil)
        // "001" is the world, "fi" is no region: neither names a country.
        #expect(HomeCountry.resolve(picked: nil, region: "001", in: guidance) == nil)
        #expect(HomeCountry.resolve(picked: nil, region: "fi", in: guidance) == nil)
        // A pick that is no country is passed over.
        #expect(HomeCountry.resolve(picked: "?", region: "SE", in: guidance) == "SE")
    }
}
