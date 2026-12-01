import SwiftUI

/// One pharmacy in full: the web's `components/PharmacySheet.tsx`, in the web's order.
///
/// 1. the name, whether it is open and how far it is, large;
/// 2. the main actions as one row of buttons: the route, the call, the medicine search;
/// 3. the hours and the contacts, an inset group of their own;
/// 4. everything else that can be done, as rows of a list: the next open pharmacy, the other map
///    app, the counter card abroad, and where pharmacies take turns and this one is not open, the
///    duty lookup.
///
/// It takes the list's place in the results' sheet, as on the web: no sheet of its own over it.
/// The visitors' reports are the web's alone: this app has no server.
///
/// The route and the call are hand-offs. The route link carries only the pharmacy's position: the
/// map app uses its own location for the start (PLAN.md 7.6).
struct PharmacyDetails: View {
    let row: Row
    /// The street, and the town when it is not the one the results are named by.
    let address: String?
    let now: Int
    /// The next open pharmacy other than this one, for "Ei varastossa?".
    let next: Row?
    /// Abroad: the language of the counter card, which is offered here too.
    let counterIn: String?
    /// Where the prescription is from.
    let home: String?
    let guidance: Guidance?
    /// When the results' data was fetched, for the footer.
    let footer: SheetFooter
    let finger: SheetFinger
    let onClose: () -> Void
    let onSelect: (Row) -> Void
    let onMedicine: () -> Void
    let onCounter: () -> Void
    /// Where its sections end, for the place the sheet rests at.
    let onMeasure: ([SheetFold.Section: CGFloat]) -> Void
    /// Hands out the way to scroll to its top, for when the sheet comes down.
    let onScroller: (@escaping () -> Void) -> Void

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var glyphSize: CGFloat = 26

    /// What the details show by the pharmacy's country, from the web's export (`Details`).
    private var details: Details? { guidance?.details }
    private var provider: Details.Medicine.Provider? { details?.provider(for: pharmacy.country) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    head
                    summary
                    PharmacyActions(row: row, provider: provider, details: details, finger: finger, onMedicine: onMedicine)
                        .ends(.actions)
                    if !facts.isEmpty {
                        FactsGroup(facts: facts, stacked: typeSize.isAccessibilitySize)
                            .ends(.facts)
                    }
                    RowGroup(rows: rows)
                    dutySection
                    footnote
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 18)
                .coordinateSpace(name: SheetEnds.space)
                .id(Self.top)
                footer
            }
            .onPreferenceChange(SheetEnds.self) { ends in onMeasure(ends) }
            .onAppear { onScroller { withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(Self.top, anchor: .top) } } }
        }
    }

    private static let top = "details-top"

    private var pharmacy: TilePharmacy { row.pharmacy }
    private var name: String { pharmacy.name ?? texts.fallbackName }
    private var walking: Bool { Handoff.withinWalk(row.meters) }
    private var travel: Travel { texts.travel(row) }

    // MARK: The name, and the way out

    @ViewBuilder
    private var head: some View {
        if typeSize.isAccessibilitySize {
            // With the largest text sizes the close button has a row of its own: the name gets the whole width.
            VStack(alignment: .leading, spacing: 0) {
                closeButton
                    .frame(maxWidth: .infinity, alignment: .trailing)
                title
            }
        } else {
            HStack(alignment: .top, spacing: 12) {
                title
                closeButton
            }
        }
    }

    private var title: some View {
        HStack(alignment: .top, spacing: 12) {
            CrossGlyph(kind: row.glyph, size: glyphSize)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .type(.xl, 700, line: 1.15, tracking: -0.01)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("pharmacy-name")
                if let address {
                    Text(address)
                        .type(.m, line: 1.5)
                        .foregroundStyle(Palette.ink2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var closeButton: some View {
        RoundButton(icon: .close, label: texts.close) { finger.press(onClose) }
            .accessibilityIdentifier("close")
            .padding(.top, -2)
            .padding(.trailing, -8)
    }

    // MARK: Open or closed, and how far

    private var summary: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                StatusLine(row: row, now: now)
                    .type(.l, 650, line: 1.25)
                CheckedLine(row: row, now: now)
                // Hours that are missing or can't be read are the first thing worth correcting.
                if hoursUnknown, let note = URL(string: Handoff.osmNote(at: pharmacy.position)) {
                    Button { finger.press { openURL(note) } } label: {
                        Text(texts.fix).type(.s, line: 1.5).underline().foregroundStyle(Palette.link).multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(texts.fixLabel(name))
                }
                if pharmacy.dispensing == false {
                    Text(texts.noPrescriptions)
                        .type(.s, line: 1.5)
                        .foregroundStyle(Palette.ink2)
                }
                // With the largest text sizes the distance goes under the status, so neither is squeezed.
                if typeSize.isAccessibilitySize {
                    Text(travel.line)
                        .type(.body, 650)
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel(travel.spoken)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                CardTravel(travel: travel, full: true)
            }
        }
    }

    private var hoursUnknown: Bool {
        switch row.status {
        case .missing, .unparseable, .uncertain: true
        default: false
        }
    }

    // MARK: Everything else, as rows

    private var rows: [GroupRow] {
        var rows: [GroupRow] = []
        if let next {
            rows.append(GroupRow(id: "next-open", front: .cross(next.glyph), title: texts.outOfStockTitle, sub: texts.nextDetails(next, now: now)) { finger.press { onSelect(next) } })
        }
        if let google = URL(string: Handoff.googleDirections(to: pharmacy.position, walking: walking)) {
            rows.append(GroupRow(id: "google-route", front: .icon(walking ? .walk : .directions), title: texts.googleRoute, leaves: true) { finger.press { openURL(google) } })
        }
        if let counterIn {
            rows.append(GroupRow(id: "show-at-counter", front: .icon(.card), title: texts.showAtCounter, sub: texts.counterCardIn(counterIn)) { finger.press(onCounter) })
        }
        return rows
    }

    // MARK: The pharmacy on duty, where pharmacies take turns and this one is not open

    @ViewBuilder
    private var dutySection: some View {
        if let details, let duty = details.duty(for: pharmacy.country, status: row.status) {
            DutySection(duty: duty, words: details.duty.texts, country: guidance?.homeEntry(pharmacy.country)?.name(texts.language) ?? pharmacy.country, finger: finger)
        }
    }

    // MARK: What OpenStreetMap knows of it

    private var facts: [Fact] {
        var facts: [Fact] = []

        // The week as a door sign. Hours that are not times are shown as OpenStreetMap writes them.
        var lines = Week.lines(of: pharmacy, now: now).map(texts.weekLine)
        if lines.isEmpty {
            switch row.status {
            case .unparseable(let raw), .uncertain(let raw): if !raw.isEmpty { lines = [raw] }
            default: break
            }
        }
        if !lines.isEmpty { facts.append(Fact(label: texts.hours, lines: lines)) }

        if let wheelchair = pharmacy.wheelchair {
            let text = [texts.wheelchair(wheelchair), pharmacy.wheelchairNote].compactMap { $0 }.joined(separator: ". ")
            facts.append(Fact(label: texts.accessibility, lines: [text]))
        }
        if let phone = pharmacy.phone {
            facts.append(Fact(label: texts.phone, lines: [phone]))
        }
        if let address = pharmacy.email.flatMap(Handoff.emailAddress) {
            var fact = Fact(label: texts.email, lines: [address], link: URL(string: "mailto:\(address)"))
            // A doctor can email the prescription here: abroad, where the research trip saw it work (`Details`).
            if let details, let line = details.doctorEmail(country: pharmacy.country, email: pharmacy.email, home: home) {
                let words = details.doctorEmail.texts, language = texts.language
                fact.doctor = DoctorLine(address: line.address, copy: words.copy(language), copyLabel: words.copyLabel(language), copied: words.copied(language), sends: words.sends(language), label: words.field(language), field: line.field(language))
            }
            facts.append(fact)
        }
        if let website = pharmacy.website, let host = Handoff.websiteHost(website) {
            facts.append(Fact(label: texts.website, lines: [host], link: URL(string: website)))
        }
        return facts
    }

    // MARK: Where the route goes, whose data this is, and how to correct it

    private var footnote: some View {
        Text(footnoteText)
            .type(.xs, line: 1.45)
            .foregroundStyle(Palette.meta)
            .tint(Palette.link)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("footnote")
    }

    private var footnoteText: AttributedString {
        let source = pharmacy.checkDate.map(texts.sourceChecked) ?? texts.source
        var text = AttributedString("\(texts.handOff) \(source) \(texts.wrong) ")
        var fix = AttributedString(texts.fix)
        fix.link = URL(string: Handoff.osmNote(at: pharmacy.position))
        fix.underlineStyle = .single
        text.append(fix)
        text.append(AttributedString("."))
        return text
    }
}

/// The country's duty lookup, as the web draws it (`components/DutyParts.tsx`): why this app's
/// hours may miss the pharmacy on duty, the ways to find it, and the page that says so.
struct DutySection: View {
    let duty: Details.Duty.Country
    let words: Details.Duty.Texts
    let country: String
    let finger: SheetFinger

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(words.title(texts.language))
                .type(.m, 650, line: 1.5)
                .foregroundStyle(Palette.ink2)
                .accessibilityAddTraits(.isHeader)
            // Why this app's hours may miss it, and where no lookup exists, what a closed door shows.
            Text(why)
                .type(.m, line: 1.45)
                .foregroundStyle(Palette.ink2)
            if !rows.isEmpty { RowGroup(rows: rows) }
            Text(source)
                .type(.s, line: 1.45)
                .foregroundStyle(Palette.meta)
                .tint(Palette.link)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var why: String {
        let why = words.why(texts.language).filling(["country": country])
        return duty.lookup == nil && duty.door == true ? "\(why) \(words.door(texts.language))" : why
    }

    private var rows: [GroupRow] {
        let language = texts.language
        var rows: [GroupRow] = []
        if let lookup = duty.lookup, let url = URL(string: lookup.url(language)) {
            rows.append(GroupRow(id: "duty-lookup", front: .icon(.search), title: (lookup.covers == "regions" ? words.regions : words.find)(language), sub: lookup.site, leaves: true) { finger.press { openURL(url) } })
        }
        if let phone = duty.phone, let call = URL(string: "tel:\(phone.tel)") {
            rows.append(GroupRow(id: "duty-phone", front: .icon(.phone), title: words.call(language).filling(["number": phone.shown]), sub: phone.price?(language)) { finger.press { openURL(call) } })
        }
        return rows
    }

    /// "Lähde: Saksan apteekkarijärjestöjen liitto ABDA, luettu 28.11.2026.", the publisher as a link to its page.
    private var source: AttributedString {
        let line = words.source(texts.language).filling(["checked": texts.format.date(duty.source.checked)])
        let parts = line.components(separatedBy: "{by}")
        var text = AttributedString(parts.first ?? "")
        var by = AttributedString(duty.source.by(texts.language))
        by.link = URL(string: duty.source.url)
        by.underlineStyle = .single
        text.append(by)
        text.append(AttributedString(parts.dropFirst().joined()))
        return text
    }
}

/// One fact of a pharmacy: what it is, and its lines.
private struct Fact: Identifiable {
    var label: String
    var lines: [String]
    /// Where pressing the value leads: the pharmacy's own email or website.
    var link: URL?
    /// With the email: that a doctor can send the prescription there, and the way to copy the address.
    var doctor: DoctorLine?

    var id: String { label }
}

/// The doctor's email line, as the web's `components/DoctorEmailParts.tsx`: the address to
/// copy, the sentence, and the research trip's result under the label every such line has.
struct DoctorLine {
    var address: String
    var copy: String
    var copyLabel: String
    var copied: String
    var sends: String
    var label: String
    var field: String
}

/// The hours and the contacts: an inset group, a rule between one fact and the next. Two
/// columns, so the values start on one line down the group; with the largest text sizes the
/// label stands above its value.
private struct FactsGroup: View {
    let facts: [Fact]
    let stacked: Bool

    var body: some View {
        contents
            .padding(.horizontal, 14)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.inset, in: RoundedRectangle(cornerRadius: WebRadius.group, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("facts")
    }

    @ViewBuilder
    private var contents: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(facts) { fact in stackedFact(fact) }
            }
        } else {
            SwiftUI.Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 0) {
                ForEach(facts) { fact in gridFact(fact) }
            }
        }
    }

    private func isFirst(_ fact: Fact) -> Bool { fact.id == facts.first?.id }

    private func stackedFact(_ fact: Fact) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            label(fact)
            FactValue(fact: fact)
            if let doctor = fact.doctor { DoctorNote(line: doctor) }
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { if !isFirst(fact) { rule } }
    }

    @ViewBuilder
    private func gridFact(_ fact: Fact) -> some View {
        if !isFirst(fact) { rule }
        GridRow(alignment: .firstTextBaseline) {
            label(fact)
                .padding(.vertical, 10)
            FactValue(fact: fact)
                .padding(.vertical, 10)
        }
        // A second value of the same row, across both columns: what a doctor can do with the address above.
        if let doctor = fact.doctor {
            DoctorNote(line: doctor)
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var rule: some View {
        Rectangle().fill(Palette.insetRule).frame(height: 1)
            .gridCellUnsizedAxes(.horizontal)
    }

    private func label(_ fact: Fact) -> some View {
        Text(fact.label)
            .type(.s, line: 1.6)
            .foregroundStyle(Palette.ink2)
            // Read with its value: "Aukioloajat, Ma–pe 8.00–21.00, …".
            .accessibilityHidden(true)
    }
}

private struct FactValue: View {
    let fact: Fact

    @State private var copied = false

    var body: some View {
        if let doctor = fact.doctor {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                lines
                // Copies the address and does nothing else: no request, nothing kept.
                Button {
                    UIPasteboard.general.string = doctor.address
                    copied = true
                    AccessibilityNotification.Announcement(doctor.copied).post()
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        copied = false
                    }
                } label: {
                    // Both words take the same place, so the address does not move when one gives way to the other.
                    ZStack(alignment: .trailing) {
                        Text(doctor.copy).opacity(copied ? 0 : 1)
                        Text(doctor.copied).opacity(copied ? 1 : 0)
                    }
                    .type(.s, 650)
                    .foregroundStyle(copied ? Palette.ink2 : Palette.link)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, -12)
                .accessibilityLabel(copied ? doctor.copied : doctor.copyLabel)
                .accessibilityIdentifier("copy-email")
            }
        } else {
            lines
        }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let link = fact.link, let line = fact.lines.first {
                Link(destination: link) {
                    Text(Self.breakable(line))
                        .underline()
                        .type(.b, line: 1.4)
                        .foregroundStyle(Palette.link)
                        .multilineTextAlignment(.leading)
                }
                .accessibilityLabel("\(fact.label), \(line)")
            } else {
                ForEach(fact.lines, id: \.self) { line in
                    Text(line)
                        .type(.b, line: 1.4)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(ReadAsOne(label: fact.link == nil ? "\(fact.label), \(fact.lines.joined(separator: ", "))" : nil))
    }

    /// A fact that is a link stays a link of its own; one that is text is read as one.
    private struct ReadAsOne: ViewModifier {
        let label: String?

        func body(content: Content) -> some View {
            if let label {
                content.accessibilityElement(children: .ignore).accessibilityLabel(label)
            } else {
                content
            }
        }
    }

    /// An address too long for its line breaks after its at sign or before a dot, and nowhere
    /// else: a hyphen the system put into an email address would read as part of it.
    private static func breakable(_ address: String) -> String {
        address.replacingOccurrences(of: "@", with: "@\u{200B}").replacingOccurrences(of: ".", with: "\u{200B}.")
    }
}

/// What a doctor can do with the address above, and what the trip saw of it.
private struct DoctorNote: View {
    let line: DoctorLine

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(line.sends)
                .type(.s, line: 1.45)
                .foregroundStyle(Palette.ink)
            Text("\(Text(line.label).fontWeight(.semibold).foregroundStyle(Palette.ink)) \(line.field)")
                .type(.s, line: 1.45)
                .foregroundStyle(Palette.ink2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("doctor-email")
    }
}
