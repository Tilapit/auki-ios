import SwiftUI

/// The sheet over the map, as the web's: the results, and when a pharmacy is opened, its details
/// in their place. It is one sheet, and nothing is stacked over it.
///
/// The results are the web's first view: the card of the pharmacy that leads, then the others as
/// one row, "Muut lähellä · N apteekkia", which is the way to the list under it. The sheet rests
/// under a whole section (`SheetFold`), so the map keeps the rest of the screen.
struct ResultsSheet: View {
    let listing: Listing
    let now: Int
    /// Where the sheet stands with the results in it.
    let rest: ResultsView.Rest
    /// The picked pharmacy: its row is marked, and the card is about it.
    let selectedID: String?
    /// The pharmacy whose details are in the sheet, in the results' place.
    let opened: Row?
    /// True when the details are fully up: what the grabber does next.
    let openedInFull: Bool
    /// The sheet's lower places, and where the way to the list lies while it stands at its card.
    let places: SheetFold.Places
    /// How tall the sheet is at its card, all the way down.
    let cardHeight: CGFloat
    /// A row or a marker: the pharmacy's details, with the map above them.
    let onSelect: (Row) -> Void
    /// A press on the card: its pharmacy's details in full.
    let onOpen: (Row) -> Void
    /// The details closed: the results are there again.
    let onClose: () -> Void
    /// "Palaa lähimpään auki olevaan": the pick is let go, and the card and the route are the nearest one's again.
    let onNearest: () -> Void
    /// "Muut lähellä": the list.
    let onExpand: () -> Void
    /// The grabber pressed: one place up, or down from the list.
    let onGrabber: () -> Void
    /// Hands out the way to scroll to the card, for when the sheet comes down from the list; and to the top of the details.
    let onScroller: (_ details: Bool, @escaping () -> Void) -> Void
    /// Where the sections end, of the results or of a pharmacy's details, for the places the sheet rests at.
    let onMeasure: (_ details: String?, [SheetFold.Section: CGFloat]) -> Void

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The country picked in the banner, kept on the device; empty while none has been picked.
    @AppStorage(HomeCountry.key) private var pickedHome = ""
    @State private var counterOpen = false
    /// The prescription's section was asked for at home, from the footer.
    @State private var asked = false
    /// The pharmacy the medicine sheet was opened from.
    @State private var medicineFor: Row?
    /// What to bring into view, once.
    @State private var scrollTarget: String?
    /// The finger on the sheet: one that has dragged it presses nothing in it.
    @State private var finger = SheetFinger()

    private let guidance = Guidance.bundled
    private var details: Details? { guidance?.details }

    /// True when the sheet is fully up, with the list in view.
    private var expanded: Bool { rest == .list }

    /// True while the way to the list lies over this section: what can't be seen isn't there for VoiceOver either.
    private func covered(_ section: SheetFold.Section) -> Bool { (rest == .card || rest == .peek) && places.covers(section) }

    /// The country of the pharmacy the card leads with: at a border the guidance matches the pharmacy the user is sent to.
    private var here: String? { (listing.lead ?? listing.firstToOpen ?? listing.rows.first)?.pharmacy.country }

    /// Where the prescription is from: the one picked, else the device's region. Nobody is asked.
    private var home: String? {
        guidance.flatMap { HomeCountry.resolve(picked: pickedHome.isEmpty ? nil : pickedHome, region: HomeCountry.deviceRegion, in: $0) }
    }

    /// True in a country the guidance covers.
    private var isCovered: Bool {
        guard let guidance, let here else { return false }
        return guidance.hereEntry(here) != nil
    }

    /// The prescription's section: not at home, where there is nothing to say, unless it was asked
    /// for from the footer. The device's region can be wrong at home too.
    private var abroad: Bool { isCovered && (home != here || asked) }

    private var guide: Guidance.Guide? { abroad ? guidance?.guide(home: home, here: here) : nil }

    /// "Näytä apteekissa" is offered only where the card has something to ask for. The language it is in.
    private var counterIn: String? {
        guard let guide, let card = guide.card, !card.formats.isEmpty else { return nil }
        return guide.inLanguage(texts.language)
    }

    /// The place the results are named by in the bar: an address says its town only when it is another.
    private func address(_ row: Row) -> String? { listing.address(of: row, searched: model.place?.name, in: texts.language) }

    private func provider(_ row: Row) -> Details.Medicine.Provider? { details?.provider(for: row.pharmacy.country) }

    var body: some View {
        VStack(spacing: 0) {
            SheetGrabber(label: (opened == nil ? expanded : openedInFull) ? texts.showLess : texts.showMore, action: onGrabber)
            ZStack(alignment: .top) {
                // Kept under the details, out of sight and reach: the list comes back where it was left.
                results
                    .opacity(opened == nil ? 1 : 0)
                    .allowsHitTesting(opened == nil)
                    .accessibilityHidden(opened != nil)
                if let opened {
                    PharmacyDetails(
                        row: opened, address: address(opened), now: now, next: listing.nextOpen(after: opened), counterIn: counterIn, home: home,
                        guidance: guidance, footer: footer, finger: finger,
                        onClose: onClose,
                        onSelect: onSelect,
                        onMedicine: { medicineFor = opened },
                        onCounter: { counterOpen = true },
                        onMeasure: { onMeasure(opened.id, $0) },
                        onScroller: { onScroller(true, $0) }
                    )
                    .id(opened.id)
                }
            }
        }
        .follows(finger)
        .tint(Palette.action)
        .fullScreenCover(isPresented: $counterOpen) {
            if let card = guide?.card {
                CounterCard(card: card, initialFormat: Self.counterFormat) { counterOpen = false }
                    .environment(\.texts, texts)
            }
        }
        .sheet(item: $medicineFor) { row in
            if let details, let provider = provider(row) {
                MedicineSheet(provider: provider, medicine: details.medicine, pharmacyName: row.pharmacy.name ?? texts.fallbackName, phone: row.pharmacy.phone) { medicineFor = nil }
                    .environment(\.texts, texts)
                    .presentationDetents([.large])
                    .presentationBackground(Palette.sheet)
            }
        }
        #if DEBUG
        .task {
            // `-banner open`: the banner's details are brought into view; `-counter <format>`: the card opens by itself;
            // `-medicine open`: the medicine sheet does, where the pharmacy's country has a stock search.
            guard Self.counterFormat != nil || Self.bannerStartsOpen || DebugOptions.value("medicine") == "open" else { return }
            try? await Task.sleep(for: .seconds(1.5))
            if Self.bannerStartsOpen, abroad { scrollTarget = "banner-sources" }
            if Self.counterFormat != nil, guide?.card != nil { counterOpen = true }
            if DebugOptions.value("medicine") == "open", let row = opened ?? listing.headed, provider(row) != nil { medicineFor = row }
        }
        #endif
    }

    private var footer: SheetFooter { SheetFooter(fetched: listing.fetched, onFoot: listing.onFoot) }

    /// The footer's way to the prescription's section, where that is not shown by itself.
    private var onPrescription: (() -> Void)? {
        guard isCovered, home == here, !asked, !listing.isStale else { return nil }
        return {
            finger.press {
                asked = true
                scrollTarget = "banner"
            }
        }
    }

    // MARK: The results

    private var list: [Row] { listing.isStale ? listing.rows : listing.others }

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 18) {
                        if model.positionIsApproximate {
                            Notice(title: texts.approximateTitle, body: texts.approximateBody)
                        }
                        if listing.isStale {
                            Notice(title: texts.staleTitle, body: listing.fetched.map { texts.staleBody(fetched: $0) })
                                .ends(.card)
                            if abroad { banner }
                        } else {
                            card
                                .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .ends(.lead)

                    if !list.isEmpty {
                        // (The room over it is not padding of its own: what VoiceOver frames is the row.)
                        Color.clear.frame(height: 18)
                        othersRow()
                            .ends(.others)
                            .id(Self.listTop)
                            // One of the two is the way to the list at a time.
                            .accessibilityHidden(places.lifted != nil && (rest == .card || rest == .peek))

                        ForEach(list) { row in
                            PharmacyRow(row: row, now: now, selected: row.id == selectedID, ruled: row.id != list.first?.id) { finger.press { onSelect(row) } }
                                .equatable()
                                .id(row.id)
                        }
                    }

                    SheetFooter(fetched: listing.fetched, onFoot: listing.onFoot, onPrescription: onPrescription)
                        .padding(.top, 18)
                }
                .coordinateSpace(name: SheetEnds.space)
                .id(Self.top)
            }
            .onPreferenceChange(SheetEnds.self) { ends in onMeasure(nil, ends) }
            .overlay(alignment: .top) {
                if let lifted = places.lifted, !list.isEmpty {
                    // The way to the list, right under the last whole section that fits: over the later
                    // ones, which a pull up shows. It is gone as soon as the sheet leaves its card.
                    LiftedRow(top: lifted, cardHeight: cardHeight) { gone in
                        othersRow {
                            // Gone at once: under it the list is already there.
                            gone()
                            onExpand()
                            proxy.scrollTo(Self.listTop, anchor: .top)
                        }
                    }
                }
            }
            // The card leads again, whatever the list was scrolled to: under the details, or with the way back.
            .onChange(of: selectedID) { if opened == nil { proxy.scrollTo(Self.top, anchor: .top) } }
            // Down from the list: the sheet rests with the card in it, not with the row the list was scrolled to.
            .onAppear { onScroller(false) { withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(Self.top, anchor: .top) } } }
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                if reduceMotion {
                    proxy.scrollTo(target, anchor: .center)
                } else {
                    withAnimation { proxy.scrollTo(target, anchor: .center) }
                }
                scrollTarget = nil
            }
        }
    }

    private static let top = "sheet-top"
    private static let listTop = "list-top"

    private func othersRow(action: (() -> Void)? = nil) -> some View {
        OthersRow(
            // With no card above it, these are not the others.
            title: listing.isStale || listing.headed == nil ? texts.nearest : texts.others,
            count: list.count,
            order: listing.onFoot ? texts.byWalking : texts.byStraight,
            // The one that is lifted is the way to the list, never its heading.
            expanded: expanded && action == nil,
            action: { finger.press(action ?? onExpand) }
        )
    }

    private var banner: some View {
        Group {
            if let guidance {
                CountryBanner(guidance: guidance, home: home, onHome: { pickedHome = $0 }, guide: guide, startsOpen: Self.bannerStartsOpen)
                    .id("banner")
            }
        }
    }

    #if DEBUG
    private static var counterFormat: Guidance.Format? { DebugOptions.value("counter").flatMap(Guidance.Format.init(rawValue:)) }
    private static var bannerStartsOpen: Bool { DebugOptions.value("banner") == "open" }
    #else
    private static let counterFormat: Guidance.Format? = nil
    private static let bannerStartsOpen = false
    #endif

    // MARK: The card

    /// The card: the nearest open pharmacy. When nothing nearby is open, the one that opens first, and 112.
    private var card: some View {
        VStack(alignment: .leading, spacing: 16) {
            if listing.picked(selectedID) == nil, dutyPlace == .lead, let duty, let details {
                DutySection(duty: duty, words: details.duty.texts, country: countryName, finger: finger)
                    .padding(.bottom, 16)
                    .overlay(alignment: .bottom) { Rectangle().fill(Palette.hair2).frame(height: 1) }
            }
            if let pick = listing.picked(selectedID) {
                // A pharmacy the user picked stays on the card, with its route on the map, until another
                // is picked or the one press under it goes back to the nearest.
                lead(
                    pick, label: texts.picked,
                    ehditko: pick.walk.map { Ehditko.answer(status: pick.status, walkMin: $0.minutes, now: now) } ?? .none,
                    rows: [backRow, counterRow]
                )
            } else if let nearest = listing.lead {
                lead(nearest, label: texts.nearestOpen, ehditko: listing.ehditko, context: context, rows: isTooLate ? [dutyRow] : [dutyRow, nextRow(listing.nextOpen), counterRow])
                // Too late for the one that is open: the next one a walk still reaches in time.
                if isTooLate, let next = listing.nextOpen {
                    second(next, label: texts.nextOpen, promoted: true)
                }
                if listing.leadIsFar, let first = listing.firstToOpen {
                    second(first, label: texts.opensFirst, promoted: false)
                }
            } else {
                if let first = listing.firstToOpen {
                    // No route to a closed door: its hours are what is worth opening.
                    lead(first, label: texts.opensFirst, showsActions: false, rows: [detailsRow(first), medicineRow(first)])
                }
                EmergencyLine()
                    .ends(.second)
                    .ends(.keep)
            }
            if abroad { banner.accessibilityHidden(covered(.lead)) }
        }
    }

    private func lead(_ row: Row, label: String, ehditko: Ehditko.Answer = .none, context: [String] = [], showsActions: Bool = true, rows: [GroupRow?]) -> some View {
        LeadCard(
            label: label, row: row, address: address(row), now: now, ehditko: ehditko, context: context, showsActions: showsActions,
            provider: provider(row), details: details, finger: finger, rows: rows.compactMap { $0 }, keepsRows: rows.contains { $0?.id.hasPrefix("duty") == true || $0?.id == "back-to-nearest" },
            coversRows: covered(.rows),
            onOpen: { finger.press { onOpen(row) } },
            onMedicine: { medicineFor = row }
        )
    }

    private func second(_ row: Row, label: String, promoted: Bool) -> some View {
        SecondCard(
            label: label, row: row, now: now, promoted: promoted, provider: provider(row), details: details, finger: finger,
            onOpen: { finger.press { onOpen(row) } },
            onMedicine: { medicineFor = row }
        )
        .ends(.second)
        .ends(promoted ? .keep : nil)
        .accessibilityHidden(covered(.second))
    }

    private var isTooLate: Bool {
        if case .tooLate = listing.ehditko { true } else { false }
    }

    /// What lies nearer than the pharmacy the card leads with.
    private var context: [String] {
        var lines: [String] = []
        if listing.leadIsFar, listing.firstToOpen != nil, listing.closerClosed >= 3, listing.closerClosed == listing.rows.count { lines.append(texts.closerClosed(listing.closerClosed)) }
        if listing.closerUnknown > 0 { lines.append(texts.closerUnknown(listing.closerUnknown)) }
        return lines
    }

    // MARK: Its rows

    private func nextRow(_ next: Row?) -> GroupRow? {
        next.map { next in
            GroupRow(id: "next-open", front: .cross(next.glyph), title: texts.outOfStockTitle, sub: texts.nextDetails(next, now: now)) { finger.press { onSelect(next) } }
        }
    }

    private var counterRow: GroupRow? {
        counterIn.map { language in
            GroupRow(id: "show-at-counter", front: .icon(.card), title: texts.showAtCounter, sub: texts.counterCardIn(language)) { finger.press { counterOpen = true } }
        }
    }

    /// The one press back from a picked pharmacy to the one the results lead with: what it does, and which pharmacy that is.
    private var backRow: GroupRow? {
        listing.headed.map { nearest in
            GroupRow(
                id: "back-to-nearest", front: .icon(.back), title: listing.lead == nil ? texts.backToFirstToOpen : texts.backToNearestOpen,
                sub: "\(nearest.pharmacy.name ?? texts.fallbackName) · \(texts.travel(nearest).primary)"
            ) { finger.press(onNearest) }
        }
    }

    private func detailsRow(_ row: Row) -> GroupRow? {
        GroupRow(id: "show-details", front: .icon(.clock), title: texts.showDetails) { finger.press { onOpen(row) } }
    }

    private func medicineRow(_ row: Row) -> GroupRow? {
        guard let details, let provider = provider(row) else { return nil }
        return GroupRow(id: "medicine", front: .icon(.search), title: details.medicine.texts.title(texts.language), sub: provider.texts.site(texts.language)) { finger.press { medicineFor = row } }
    }

    // MARK: The pharmacy on duty, where pharmacies take turns

    private var duty: Details.Duty.Country? {
        guard let here, let entry = details?.duty.countries[here], entry.rotates else { return nil }
        return entry
    }

    private var dutyPlace: Listing.DutyPlace? { duty == nil ? nil : listing.dutyPlace }

    private var countryName: String { here.map { guidance?.homeEntry($0)?.name(texts.language) ?? $0 } ?? "" }

    /// The lookup as one row of the card's own list, where our answer stays first: it also says why it is there.
    private var dutyRow: GroupRow? {
        guard dutyPlace == .row, let duty, let words = details?.duty.texts else { return nil }
        let language = texts.language
        if let lookup = duty.lookup, let url = URL(string: lookup.url(language)) {
            return GroupRow(id: "duty-lookup", front: .icon(.search), title: (lookup.covers == "regions" ? words.regions : words.find)(language), sub: "\(lookup.site): \(words.turns(language))", leaves: true) { finger.press { openURL(url) } }
        }
        if let phone = duty.phone, let call = URL(string: "tel:\(phone.tel)") {
            return GroupRow(id: "duty-phone", front: .icon(.phone), title: words.call(language).filling(["number": phone.shown]), sub: [words.callSub(language), phone.price?(language)].compactMap { $0 }.joined(separator: ". ")) { finger.press { openURL(call) } }
        }
        return nil
    }

}

/// Drawn again only for what it shows: its actions lead to the same place whichever of them it holds.
extension ResultsSheet: Equatable {
    nonisolated static func == (a: ResultsSheet, b: ResultsSheet) -> Bool {
        a.listing == b.listing && a.now == b.now && a.rest == b.rest && a.selectedID == b.selectedID && a.opened == b.opened
            && a.openedInFull == b.openedInFull && a.places == b.places && a.cardHeight == b.cardHeight
    }
}

extension PharmacyRow: Equatable {
    nonisolated static func == (a: PharmacyRow, b: PharmacyRow) -> Bool {
        a.row == b.row && a.now == b.now && a.selected == b.selected && a.ruled == b.ruled
    }
}

/// Where a section of the sheet ends, measured in the sheet's own content, so that scrolling it changes nothing.
struct SheetEnds: PreferenceKey {
    static let space = "sheet-content"
    static let defaultValue: [SheetFold.Section: CGFloat] = [:]

    static func reduce(value: inout [SheetFold.Section: CGFloat], nextValue: () -> [SheetFold.Section: CGFloat]) {
        value.merge(nextValue()) { max($0, $1) }
    }
}

extension View {
    /// Marks the lower edge of a section of the sheet (`SheetFold`). Nil marks nothing.
    func ends(_ section: SheetFold.Section?) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: SheetEnds.self, value: section.map { [$0: proxy.frame(in: .named(SheetEnds.space)).maxY] } ?? [:])
            }
        }
    }
}

/// The sheet's grabber, drawn by the app so that it is seen: about 3:1 against the sheet in
/// both themes, as the web's, where the system's own is about 1.3:1 by day. A press moves the
/// sheet one place, as a press on the system's does.
struct SheetGrabber: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Capsule()
                .fill(Palette.grabber)
                .frame(width: 40, height: 5)
                // 88 points wide and the height of the grabber's strip: beside it a finger is on the sheet's content.
                .frame(width: 88, height: SheetFold.grabber)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier("sheet-grabber")
        .frame(maxWidth: .infinity)
    }
}

/// The way to the list where it lies over what comes after the card's last whole section: on the
/// sheet's own ground down to its edge, and only while the sheet stands at its card.
private struct LiftedRow<Content: View>: View {
    let top: CGFloat
    let cardHeight: CGFloat
    @ViewBuilder let content: (_ gone: @escaping () -> Void) -> Content

    /// Pulled this far above its card, the sheet already shows what it is on its way to.
    private static var listFrom: CGFloat { 24 }
    @State private var shown = true
    /// Pressed: not shown again before the sheet has been away from its card.
    @State private var pressed = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear
                .allowsHitTesting(false)
                .onGeometryChange(for: Bool.self) { $0.size.height + SheetFold.grabber < cardHeight + Self.listFrom } action: {
                    shown = $0
                    if !$0 { pressed = false }
                }
            if shown, !pressed {
                VStack(spacing: 0) {
                    Color.clear.frame(height: top)
                    Palette.sheet.frame(height: 18)
                    content { pressed = true }.background(Palette.sheet)
                    Palette.sheet
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: shown)
        .ignoresSafeArea(edges: .bottom)
    }
}

/// "Muut lähellä · 19 apteekkia": the others as one row under the card, and the way to the
/// list. With the list in view it is the list's heading, and says how the list is ordered.
private struct OthersRow: View {
    let title: String
    let count: Int
    let order: String
    let expanded: Bool
    let action: () -> Void

    @Environment(\.texts) private var texts

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .type(.body, 650, line: 1.5)
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: 12)
                Text(expanded ? order : texts.pharmacyCount(count))
                    .type(.s)
                    .foregroundStyle(Palette.meta)
                    .contentTransition(.opacity)
                if !expanded {
                    Icon(.chevron)
                        .foregroundStyle(Palette.meta)
                        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                        .padding(.trailing, -4)
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 47, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Palette.hair).frame(height: 1).padding(.horizontal, 16).opacity(expanded ? 0 : 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressedRowStyle())
        // With the list in view there is nothing more to open: it is the list's heading.
        .disabled(expanded)
        .animation(.easeOut(duration: 0.15), value: expanded)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(expanded ? .isHeader : [])
        .accessibilityIdentifier("others-row")
    }
}

/// One pharmacy of the list: glyph, name, status, distance. Pressing it opens its details, with the map above them.
private struct PharmacyRow: View {
    let row: Row
    let now: Int
    let selected: Bool
    /// A rule over it: between one row and the next.
    let ruled: Bool
    let action: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 20

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                CrossGlyph(kind: row.glyph, size: glyphSize)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    name
                        .type(.body, 650, line: 1.3)
                    StatusLine(row: row, now: now)
                        .type(.m, line: 1.4)
                    if row.pharmacy.dispensing == false {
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
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize { RowTravel(travel: travel) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(selected ? Palette.selected : Color.clear)
            .overlay(alignment: .top) {
                if ruled { Rectangle().fill(Palette.hair2).frame(height: 1) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(texts.showDetails)
        .accessibilityIdentifier("pharmacy-row")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var travel: Travel { texts.travel(row) }

    /// The name, with the street after it where the name alone doesn't tell pharmacies apart.
    private var name: Text {
        let title = Text(row.pharmacy.name ?? texts.fallbackName).foregroundStyle(Palette.ink)
        guard row.showsStreet, let street = row.pharmacy.street else { return title }
        return Text("\(title) \(Text(street).foregroundStyle(Palette.ink2).fontWeight(.regular))")
    }
}

/// Something the user should know before reading the list: the data is more than seven days old and
/// nothing is shown as open (PLAN.md 7.4), or the position is only approximate.
private struct Notice: View {
    let title: String
    let text: String?

    init(title: String, body: String?) {
        self.title = title
        self.text = body
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .type(.m, 650, line: 1.45)
            if let text {
                Text(text)
                    .type(.m, line: 1.45)
            }
        }
        .foregroundStyle(Palette.ink)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.soonTint, in: RoundedRectangle(cornerRadius: WebRadius.group, style: .continuous))
    }
}

/// Where nothing is open: the one number that always works, under a rule.
private struct EmergencyLine: View {
    @Environment(\.texts) private var texts

    var body: some View {
        if let url = URL(string: "tel:112") {
            Link(destination: url) {
                Text(texts.emergency)
                    .type(.body, 650, line: 1.5)
                    .foregroundStyle(Palette.ink)
                    .underline()
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .padding(.top, 8)
            .overlay(alignment: .top) { Rectangle().fill(Palette.hair2).frame(height: 1) }
        }
    }
}

/// Under the list and under a pharmacy's details: 112, how the distances are measured, whose data
/// it is and from when, and whose project this is.
struct SheetFooter: View {
    let fetched: Int?
    let onFoot: Bool
    /// "Resepti toisesta maasta?", at home.
    var onPrescription: (() -> Void)?

    @Environment(\.texts) private var texts

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let emergency = URL(string: "tel:112") {
                Link(destination: emergency) { Text(texts.emergency).underline().multilineTextAlignment(.leading) }
            }
            Text("\(onFoot ? texts.distancesWalking : texts.distancesStraight) \(texts.privacy)")
            if let fetched {
                Text(texts.fetched(fetched))
            }
            if let licence = URL(string: "https://www.openstreetmap.org/copyright") {
                Link(destination: licence) { Text(texts.osm).underline().multilineTextAlignment(.leading) }
            }
            if let onPrescription {
                Button(action: onPrescription) {
                    Text(texts.footerPrescription).underline().foregroundStyle(Palette.link).multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
                .accessibilityIdentifier("footer-prescription")
            }
            Text(texts.project)
        }
        .type(.xs, line: 1.5)
        .foregroundStyle(Palette.meta)
        .tint(Palette.meta)
        .fixedSize(horizontal: false, vertical: true)
        .padding(EdgeInsets(top: 14, leading: 24, bottom: 28, trailing: 24))
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(Palette.hair2).frame(height: 1) }
    }
}
