import SwiftUI

/// One pharmacy: its status, the week's opening hours, and the ways on from here. The web's
/// `components/PharmacySheet.tsx` in the system's own parts.
///
/// It is a sheet of its own over the results, as a place card is in Apple's Maps: it opens
/// at half the screen with the map and the picked marker above it, a pull down closes it,
/// and what it holds scrolls only once it is fully up (`ResultsView` sets that up).
///
/// The route and the call are hand-offs. The route link carries only the pharmacy's
/// position: the map app uses its own location for the start (PLAN.md 7.6).
struct PharmacySheet: View {
    let row: Row
    let now: Int
    /// Brings the sheet down to half the screen and the pharmacy into view above it.
    let onShowOnMap: () -> Void
    let onClose: () -> Void
    /// The grabber pressed: fully up from half the screen, and back.
    var onGrabber: () -> Void = {}

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var glyphSize: CGFloat = 24
    @ScaledMetric(relativeTo: .subheadline) private var labelWidth: CGFloat = 104
    /// The country picked in the prescription banner, kept on the device; empty while none has been picked.
    @AppStorage(HomeCountry.key) private var pickedHome = ""
    @State private var medicineOpen = false
    /// The finger on the sheet: one that has dragged it presses nothing in it.
    @State private var finger = SheetFinger()

    private let guidance = Guidance.bundled
    /// What the details show by the pharmacy's country, from the web's export (`Details`).
    private var details: Details? { guidance?.details }
    /// Where the prescription is from: the one picked, else the device's region. Nobody is asked.
    private var home: String? {
        guidance.flatMap { HomeCountry.resolve(picked: pickedHome.isEmpty ? nil : pickedHome, region: HomeCountry.deviceRegion, in: $0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                head
                    .padding(.top, 26)
                summary
                    .padding(.top, 16)
                actions
                    .padding(.top, 18)
                if !facts.isEmpty {
                    Rectangle().fill(Palette.hair).frame(height: 1)
                        .padding(.top, 20)
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(facts) { FactRow(fact: $0, labelWidth: labelWidth, stacked: typeSize.isAccessibilitySize) }
                    }
                    .padding(.vertical, 16)
                    Rectangle().fill(Palette.hair).frame(height: 1)
                }
                dutySection
                footnote
                    .padding(.top, facts.isEmpty ? 20 : 16)
                    .padding(.bottom, 28)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The grabber stays at the sheet's edge while its content scrolls.
        .overlay(alignment: .top) { SheetGrabber(label: texts.showMore, action: onGrabber) }
        .follows(finger)
        .tint(Palette.action)
        .sheet(isPresented: $medicineOpen) {
            if let details, let provider = details.provider(for: pharmacy.country) {
                MedicineSheet(provider: provider, medicine: details.medicine, pharmacyName: name, phone: pharmacy.phone) { medicineOpen = false }
                    .environment(\.texts, texts)
                    .presentationDetents([.large])
                    .presentationBackground(Palette.sheet)
            }
        }
        #if DEBUG
        // `-medicine open`: the medicine sheet opens by itself, where the pharmacy's country has a stock search.
        .task {
            guard DebugOptions.value("medicine") == "open", details?.provider(for: pharmacy.country) != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            medicineOpen = true
        }
        #endif
    }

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
                    .padding(.top, -14)
                title
            }
        } else {
            HStack(alignment: .top, spacing: 8) {
                title
                Spacer(minLength: 0)
                closeButton
                    .padding(.top, -6)
            }
        }
    }

    private var title: some View {
        HStack(alignment: .top, spacing: 12) {
            CrossGlyph(kind: row.glyph, size: glyphSize)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("pharmacy-name")
                if let address {
                    Text(address)
                        .font(.subheadline)
                        .foregroundStyle(Palette.meta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var closeButton: some View {
        Button { finger.press(onClose) } label: {
            Image(systemName: "xmark")
                .font(.footnote.weight(.bold))
                // The mark stops growing where it would outgrow its disc.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(Palette.ink)
                .frame(width: typeSize.isAccessibilitySize ? 44 : 32, height: typeSize.isAccessibilitySize ? 44 : 32)
                .background(Palette.selected, in: Circle())
                // A finger needs more than thirty-two points.
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(texts.close)
        .accessibilityIdentifier("close")
        .padding(.trailing, -6)
    }

    /// The street, and the town when the tile names one.
    private var address: String? {
        let parts = [pharmacy.street, pharmacy.city].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    // MARK: Open or closed, and how far

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            statusAndDistance
            // Old hours: the whole width under the status, not squeezed beside the distance.
            CheckedLine(row: row, now: now)
        }
    }

    private var statusAndDistance: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                StatusLine(row: row, now: now)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                // Hours that are missing or can't be read are the first thing worth correcting.
                if hoursUnknown, let note = URL(string: Handoff.osmNote(at: pharmacy.position)) {
                    Link(texts.fix, destination: note)
                        .font(.subheadline)
                        .accessibilityLabel(texts.fixLabel(name))
                }
                if pharmacy.dispensing == false {
                    Text(texts.noPrescriptions)
                        .font(.footnote)
                        .foregroundStyle(Palette.meta)
                }
                // With the largest text sizes the distance goes under the status, so neither is squeezed.
                if typeSize.isAccessibilitySize {
                    Text(travel.line)
                        .font(.headline)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(travel.spoken)
                }
            }
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(travel.primary)
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.ink)
                    Text(travel.secondary)
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Palette.meta)
                }
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(travel.spoken)
            }
        }
    }

    private var hoursUnknown: Bool {
        switch row.status {
        case .missing, .unparseable, .uncertain: true
        default: false
        }
    }

    // MARK: The route, the call, the map

    private var actions: some View {
        VStack(spacing: 10) {
            if let route = URL(string: Handoff.appleDirections(to: pharmacy.position, walking: walking)) {
                Button {
                    finger.press { openURL(route) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: walking ? "figure.walk" : "arrow.triangle.turn.up.right.diamond")
                        Text(texts.appleRoute)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        // Leaves the app.
                        Image(systemName: "arrow.up.forward.square")
                    }
                    .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("route")
            }

            // Side by side, and one under the other with the largest text sizes.
            let lower = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            lower {
                if let phone = pharmacy.phone, let call = Handoff.call(phone).flatMap(URL.init(string:)) {
                    Button {
                        finger.press { openURL(call) }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "phone")
                            Text(texts.call)
                        }
                        .frame(maxWidth: .infinity, minHeight: 26)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel(texts.callLabel(name))
                    .accessibilityIdentifier("call")
                }
                Button { finger.press(onShowOnMap) } label: {
                    Text(texts.showOnMap)
                        .frame(maxWidth: .infinity, minHeight: 26)
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("show-on-map")
            }

            // Whether a medicine is in stock: the country's own service, where it has one the app may hand over to.
            // Named as the sheet it opens, with where the check is made under the name. It asks nothing until it is pressed.
            if let details, let provider = details.provider(for: pharmacy.country) {
                Button {
                    finger.press { medicineOpen = true }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(details.medicine.texts.title(texts.language))
                                .multilineTextAlignment(.leading)
                            Text(provider.texts.site(texts.language))
                                .font(.subheadline)
                                .foregroundStyle(Palette.meta)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("medicine")
            }
        }
    }

    // MARK: The pharmacy on duty, where pharmacies take turns and this one is not open

    @ViewBuilder
    private var dutySection: some View {
        if let details, let duty = details.duty(for: pharmacy.country, status: row.status) {
            let words = details.duty.texts
            let language = texts.language
            VStack(alignment: .leading, spacing: 10) {
                Text(words.title(language))
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                // Why this app's hours may miss it, and where no lookup exists, what a closed door shows.
                Text(dutyWhy(duty, words))
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let lookup = duty.lookup, let url = URL(string: lookup.url(language)) {
                    Button {
                        finger.press { openURL(url) }
                    } label: {
                        DutyRow(icon: "magnifyingglass", title: (lookup.covers == "regions" ? words.regions : words.find)(language), sub: lookup.site, leaves: true)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("duty-lookup")
                }
                if let phone = duty.phone, let call = URL(string: "tel:\(phone.tel)") {
                    Button {
                        finger.press { openURL(call) }
                    } label: {
                        DutyRow(icon: "phone", title: words.call(language).filling(["number": phone.shown]), sub: [words.callSub(language), phone.price?(language)].compactMap { $0 }.joined(separator: ". "), leaves: false)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("duty-phone")
                }
                Text(dutySource(duty, words))
                    .font(.footnote)
                    .foregroundStyle(Palette.meta)
                    .tint(Palette.action)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 16)
        }
    }

    private func dutyWhy(_ duty: Details.Duty.Country, _ words: Details.Duty.Texts) -> String {
        let country = guidance?.homeEntry(pharmacy.country)?.name(texts.language) ?? pharmacy.country
        let why = words.why(texts.language).filling(["country": country])
        return duty.lookup == nil && duty.door == true ? "\(why) \(words.door(texts.language))" : why
    }

    /// "Lähde: Saksan apteekkarijärjestöjen liitto ABDA, luettu 28.11.2026.", the publisher as a link to its page.
    private func dutySource(_ duty: Details.Duty.Country, _ words: Details.Duty.Texts) -> AttributedString {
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
        if !lines.isEmpty { facts.append(Fact(label: texts.hours, lines: lines, digits: true)) }

        if let wheelchair = pharmacy.wheelchair {
            let text = [texts.wheelchair(wheelchair), pharmacy.wheelchairNote].compactMap { $0 }.joined(separator: ". ")
            facts.append(Fact(label: texts.accessibility, lines: [text]))
        }
        if let phone = pharmacy.phone {
            facts.append(Fact(label: texts.phone, lines: [phone], digits: true))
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
            .font(.footnote)
            .foregroundStyle(Palette.meta)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var footnoteText: AttributedString {
        let source = pharmacy.checkDate.map(texts.sourceChecked) ?? texts.source
        var text = AttributedString("\(texts.handOff) \(source) \(texts.wrong) ")
        var fix = AttributedString(texts.fix)
        fix.link = URL(string: Handoff.osmNote(at: pharmacy.position))
        fix.foregroundColor = Palette.action
        fix.underlineStyle = .single
        text.append(fix)
        text.append(AttributedString("."))
        return text
    }
}

/// Drawn again only for what it shows: its actions lead to the same place whichever of them it holds.
extension PharmacySheet: Equatable {
    nonisolated static func == (a: PharmacySheet, b: PharmacySheet) -> Bool { a.row == b.row && a.now == b.now }
}

/// One fact of a pharmacy: what it is, and its lines.
private struct Fact: Identifiable {
    var label: String
    var lines: [String]
    /// Times and numbers: digits of one width, so the lines stand in columns.
    var digits = false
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

/// A row of the duty lookup: what it is, where it leads, and whether it leaves the app.
private struct DutyRow: View {
    let icon: String
    let title: String
    let sub: String
    let leaves: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .multilineTextAlignment(.leading)
                if !sub.isEmpty {
                    Text(sub)
                        .font(.subheadline)
                        .foregroundStyle(Palette.meta)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            if leaves { Image(systemName: "arrow.up.forward.square") }
        }
        .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
    }
}

/// A label on the left and what it names on the right. With the largest text sizes the label stands above.
private struct FactRow: View {
    let fact: Fact
    let labelWidth: CGFloat
    let stacked: Bool

    @State private var copied = false

    var body: some View {
        if let doctor = fact.doctor {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    row
                    // Copies the address and does nothing else: no request, nothing kept.
                    Button(copied ? doctor.copied : doctor.copy) {
                        UIPasteboard.general.string = doctor.address
                        copied = true
                        AccessibilityNotification.Announcement(doctor.copied).post()
                        Task {
                            try? await Task.sleep(for: .seconds(2))
                            copied = false
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    .padding(.vertical, -12)
                    .accessibilityLabel(copied ? doctor.copied : doctor.copyLabel)
                    .accessibilityIdentifier("copy-email")
                }
                // What a doctor can do with the address above, and what the trip saw of it.
                VStack(alignment: .leading, spacing: 3) {
                    Text(doctor.sends)
                        .font(.subheadline)
                        .foregroundStyle(Palette.ink)
                    Text("\(Text(doctor.label).fontWeight(.semibold)) \(doctor.field)")
                        .font(.footnote)
                        .foregroundStyle(Palette.meta)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("doctor-email")
            }
        } else {
            row
        }
    }

    private var row: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return layout {
            Text(fact.label)
                .font(.subheadline)
                .foregroundStyle(Palette.meta)
                .frame(width: stacked ? nil : labelWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(fact.lines, id: \.self) { line in
                    if let link = fact.link {
                        Link(destination: link) {
                            Text(Self.breakable(line))
                                .multilineTextAlignment(.leading)
                        }
                        .accessibilityLabel(line)
                    } else {
                        Text(line)
                            .foregroundStyle(Palette.ink)
                    }
                }
            }
            .font(fact.digits ? .body.monospacedDigit() : .body)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Read as one: "Aukioloajat, Ma–pe 8.00–21.00, …". A fact that is a link stays a link of its own.
        .accessibilityElement(children: fact.link == nil ? .combine : .contain)
    }

    /// An address too long for its line breaks after its at sign or before a dot, and nowhere
    /// else: a hyphen the system put into an email address would read as part of it.
    private static func breakable(_ address: String) -> String {
        address.replacingOccurrences(of: "@", with: "@\u{200B}").replacingOccurrences(of: ".", with: "\u{200B}.")
    }
}
