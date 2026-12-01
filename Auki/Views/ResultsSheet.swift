import SwiftUI

/// The sheet over the map, as the web's first view: the card of the pharmacy that leads, then
/// the others as one row, "Muut lähellä · N apteekkia", which is the way to the list under it.
/// It rests under a whole section (`SheetFold`), so the map keeps the rest of the screen.
struct ResultsSheet: View {
    let listing: Listing
    let now: Int
    /// True when the sheet is fully up, with the list in view.
    let expanded: Bool
    /// The picked pharmacy: its row is marked.
    let selectedID: String?
    /// The pick the card is about: it comes after the pick itself, once the pharmacy's sheet covers this one.
    let cardID: String?
    /// A row, a marker or the card's "Reitti": the pharmacy's sheet at half the screen, with the map above it.
    let onSelect: (Row) -> Void
    /// A press on a card: its pharmacy's details in full.
    let onOpen: (Row) -> Void
    /// "Palaa lähimpään auki olevaan": the pick is let go, and the card and the route are the nearest one's again.
    let onNearest: () -> Void
    /// "Muut lähellä": the list.
    let onExpand: () -> Void
    /// The grabber pressed: one place up, or down from the list.
    let onGrabber: () -> Void
    /// Hands out the way to scroll to the card, for when the sheet comes down from the list.
    let onScroller: (@escaping () -> Void) -> Void
    /// Where the sheet's sections end, for the places it rests at.
    let onMeasure: ([SheetFold.Section: CGFloat]) -> Void

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The country picked in the banner, kept on the device; empty while none has been picked.
    @AppStorage(HomeCountry.key) private var pickedHome = ""
    @State private var counterOpen = false
    /// What to bring into view, once.
    @State private var scrollTarget: String?
    /// The finger on the sheet: one that has dragged it presses nothing in it.
    @State private var finger = SheetFinger()

    private let guidance = Guidance.bundled

    /// The country of the pharmacy the card leads with: at a border the guidance matches the pharmacy the user is sent to.
    private var here: String? { (listing.lead ?? listing.firstToOpen ?? listing.rows.first)?.pharmacy.country }

    /// Where the prescription is from: the one picked, else the device's region. Nobody is asked.
    private var home: String? {
        guidance.flatMap { HomeCountry.resolve(picked: pickedHome.isEmpty ? nil : pickedHome, region: HomeCountry.deviceRegion, in: $0) }
    }

    /// Not at home, where there is nothing to say, and only in a country the guidance covers.
    private var abroad: Bool {
        guard let guidance, let here, guidance.hereEntry(here) != nil else { return false }
        return home != here
    }

    private var guide: Guidance.Guide? { abroad ? guidance?.guide(home: home, here: here) : nil }

    var body: some View {
        VStack(spacing: 0) {
            SheetGrabber(label: expanded ? texts.showLess : texts.showMore, action: onGrabber)
            content
        }
        .follows(finger)
        .tint(Palette.action)
        .fullScreenCover(isPresented: $counterOpen) {
            if let card = guide?.card {
                CounterCard(card: card, initialFormat: Self.counterFormat) { counterOpen = false }
                    .environment(\.texts, texts)
            }
        }
        #if DEBUG
        .task {
            // `-banner open`: the banner's details are brought into view; `-counter <format>`: the card opens by itself.
            guard Self.counterFormat != nil || Self.bannerStartsOpen else { return }
            try? await Task.sleep(for: .seconds(1.5))
            if Self.bannerStartsOpen, abroad { scrollTarget = "banner-sources" }
            if Self.counterFormat != nil, guide?.card != nil { counterOpen = true }
        }
        #endif
    }

    private var content: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if model.positionIsApproximate {
                        Notice(title: texts.approximateTitle, body: texts.approximateBody)
                            .padding(.horizontal, 20)
                            .padding(.top, 6)
                            .padding(.bottom, 14)
                    }

                    if listing.isStale {
                        Notice(title: texts.staleTitle, body: listing.fetched.map { texts.staleBody(fetched: $0) })
                            .padding(.horizontal, 20)
                            .padding(.top, 6)
                            .padding(.bottom, 12)
                            .ends(.card)
                    } else {
                        card
                            .padding(.horizontal, 20)
                            .padding(.top, 4)
                            .padding(.bottom, 14)
                            .ends(.card)
                        // "Näytä apteekissa", under the card of the pharmacy it is for: only where the card has something to ask for.
                        if let guide, let card = guide.card, !card.formats.isEmpty {
                            CounterRow(inLanguage: guide.inLanguage(texts.language)) { finger.press { counterOpen = true } }
                                .padding(.horizontal, 20)
                                .padding(.bottom, 14)
                                .ends(.counter)
                        }
                    }

                    if abroad, let guidance {
                        CountryBanner(guidance: guidance, home: home, onHome: { pickedHome = $0 }, guide: guide, startsOpen: Self.bannerStartsOpen)
                            .padding(.horizontal, 20)
                            .padding(.top, 2)
                            .padding(.bottom, 14)
                            .ends(.banner)
                    }

                    if !listing.others.isEmpty || listing.isStale {
                        OthersRow(
                            title: listing.isStale || listing.lead == nil || listing.leadIsFar ? texts.nearest : texts.others,
                            count: (listing.isStale ? listing.rows : listing.others).count,
                            order: listing.onFoot ? texts.byWalking : texts.byStraight,
                            expanded: expanded,
                            action: { finger.press(onExpand) }
                        )
                        .ends(.others)

                        ForEach(listing.isStale ? listing.rows : listing.others) { row in
                            PharmacyRow(row: row, now: now, selected: row.id == selectedID) { finger.press { onSelect(row) } }
                                .equatable()
                                .id(row.id)
                        }
                    }

                    SheetFooter(fetched: listing.fetched, onFoot: listing.onFoot)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 28)
                }
                .coordinateSpace(name: SheetEnds.space)
                .id(Self.top)
            }
            .onPreferenceChange(SheetEnds.self) { ends in onMeasure(ends) }
            // The card leads again, whatever the list was scrolled to: under the sheet that covers it, or with the way back.
            .onChange(of: cardID) { proxy.scrollTo(Self.top, anchor: .top) }
            // Down from the list: the sheet rests with the card in it, not with the row the list was scrolled to.
            .onAppear { onScroller { withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(Self.top, anchor: .top) } } }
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

    #if DEBUG
    private static var counterFormat: Guidance.Format? { DebugOptions.value("counter").flatMap(Guidance.Format.init(rawValue:)) }
    private static var bannerStartsOpen: Bool { DebugOptions.value("banner") == "open" }
    #else
    private static let counterFormat: Guidance.Format? = nil
    private static let bannerStartsOpen = false
    #endif

    /// The card: the nearest open pharmacy. When nothing nearby is open, the one that opens first, and 112.
    @ViewBuilder
    private var card: some View {
        if let pick = listing.picked(cardID) {
            // A pharmacy the user picked stays on the card, with its route on the map, until another
            // is picked or the one press under it goes back to the nearest.
            VStack(alignment: .leading, spacing: 14) {
                LeadCard(
                    label: texts.picked, row: pick, now: now,
                    ehditko: pick.walk.map { Ehditko.answer(status: pick.status, walkMin: $0.minutes, now: now) } ?? .none,
                    selected: true, first: true, onOpen: { finger.press { onOpen(pick) } }
                ) { finger.press { onSelect(pick) } }
                if let nearest = listing.headed {
                    BackToNearest(title: listing.lead == nil ? texts.backToFirstToOpen : texts.backToNearestOpen, row: nearest, action: { finger.press(onNearest) })
                }
            }
        } else if let lead = listing.lead {
            VStack(alignment: .leading, spacing: 14) {
                LeadCard(label: texts.nearestOpen, row: lead, now: now, ehditko: listing.ehditko, selected: lead.id == selectedID, first: true, onOpen: { finger.press { onOpen(lead) } }) { finger.press { onSelect(lead) } }
                // Too late for the one that is open: the next one a walk still reaches in time.
                if case .tooLate = listing.ehditko, let next = listing.nextOpen {
                    Rectangle().fill(Palette.hair).frame(height: 1)
                    LeadCard(label: texts.nextOpen, row: next, now: now, checked: false, selected: next.id == selectedID, onOpen: { finger.press { onOpen(next) } }) { finger.press { onSelect(next) } }
                }
                if listing.leadIsFar, let first = listing.firstToOpen {
                    Rectangle().fill(Palette.hair).frame(height: 1)
                    LeadCard(label: texts.opensFirst, row: first, now: now, compact: true, selected: first.id == selectedID, onOpen: { finger.press { onOpen(first) } }) { finger.press { onSelect(first) } }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if let first = listing.firstToOpen {
                    LeadCard(label: texts.opensFirst, row: first, now: now, selected: first.id == selectedID, first: true, onOpen: { finger.press { onOpen(first) } }) { finger.press { onSelect(first) } }
                }
                EmergencyLink()
            }
        }
    }
}

/// Drawn again only for what it shows: its actions lead to the same place whichever of them it holds.
extension ResultsSheet: Equatable {
    nonisolated static func == (a: ResultsSheet, b: ResultsSheet) -> Bool {
        a.listing == b.listing && a.now == b.now && a.expanded == b.expanded && a.selectedID == b.selectedID && a.cardID == b.cardID
    }
}

extension PharmacyRow: Equatable {
    nonisolated static func == (a: PharmacyRow, b: PharmacyRow) -> Bool {
        a.row == b.row && a.now == b.now && a.selected == b.selected
    }
}

/// The one press back from a picked pharmacy to the one the results lead with: what it does, and which pharmacy that is.
private struct BackToNearest: View {
    let title: String
    let row: Row
    let action: () -> Void

    @Environment(\.texts) private var texts

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.body.weight(.semibold))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .multilineTextAlignment(.leading)
                    Text("\(row.pharmacy.name ?? texts.fallbackName) · \(texts.travel(row).primary)")
                        .font(.subheadline)
                        .foregroundStyle(Palette.meta)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 26, alignment: .leading)
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("back-to-nearest")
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
    /// Marks the lower edge of a section of the results' sheet (`SheetFold`). Nil marks nothing.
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
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: 12)
                Text(expanded ? order : texts.pharmacyCount(count))
                    .font(expanded ? .footnote : .subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Palette.meta)
                    .contentTransition(.opacity)
                if !expanded {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.meta)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(Palette.hair).frame(height: 1).padding(.horizontal, 20) }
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

/// A row or a card that darkens a little under a finger, as the web's do.
struct PressedRowStyle: ButtonStyle {
    var corner: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Palette.selected.opacity(configuration.isPressed ? 1 : 0), in: RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

/// The pharmacy the results lead with: its name, how far it is, and its status in words; or,
/// when its walk is known and closing is near, ehditkö: a timeline when the walk ends within the
/// hour before closing, a warning when it would end at closing time or after it.
private struct LeadCard: View {
    let label: String
    let row: Row
    let now: Int
    var compact = false
    var ehditko: Ehditko.Answer = .none
    /// The line of old hours, for the pharmacy the card is about; not for a second one it names.
    var checked = true
    let selected: Bool
    /// The first card of the sheet: its head is what the sheet shows at its lowest place.
    var first = false
    /// A press anywhere on the card that is not a button of its own: the pharmacy's details in full.
    let onOpen: () -> Void
    /// "Reitti" or "Näytä tiedot": the pharmacy's sheet at half the screen, with the map above it.
    let action: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var glyphSize: CGFloat = 24
    @ScaledMetric(relativeTo: .headline) private var compactGlyphSize: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.meta)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                // The card opens: said by a chevron in its corner, where it takes no room from the name.
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.meta)
                    .accessibilityHidden(true)
            }
            .allowsHitTesting(false)

            HStack(alignment: .top, spacing: 12) {
                CrossGlyph(kind: row.glyph, size: compact ? compactGlyphSize : glyphSize)
                    .padding(.top, compact ? 3 : 4)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.pharmacy.name ?? texts.fallbackName)
                        .font(compact ? .headline : .title2.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let address {
                        Text(address)
                            .font(.subheadline)
                            .foregroundStyle(Palette.meta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // With the largest text sizes the distance goes under the name, so neither is squeezed.
                    if typeSize.isAccessibilitySize {
                        Text(travel.line)
                            .font(.headline)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                            .accessibilityLabel(travel.spoken)
                    }
                }
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 12)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(travel.primary)
                            .font(compact ? .headline : .title.weight(.bold))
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
            .accessibilityElement(children: .combine)
            .allowsHitTesting(false)
            .ends(first && !plainStatus ? .head : nil)

            // At the sheet's lowest place the head shows with its status under it, when that is one line.
            status
                .allowsHitTesting(false)
                .ends(first && plainStatus ? .head : nil)

            if checked && !compact {
                CheckedLine(row: row, now: now)
            }

            if row.pharmacy.dispensing == false {
                Text(texts.noPrescriptions)
                    .font(.footnote)
                    .foregroundStyle(Palette.meta)
                    .allowsHitTesting(false)
            }

            if !compact {
                // Side by side, and one under the other with the largest text sizes.
                let buttons = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                buttons {
                    if case .tooLate = ehditko {
                        // No route to a door that will be locked by then: its details, and a call that can ask them to wait.
                        Button(action: action) {
                            Text(texts.showDetails).frame(minHeight: 22)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    } else if row.status.isOpen {
                        // The web's "Reitti": it opens the pharmacy's sheet, where the route is, with the map above it.
                        Button(action: action) {
                            HStack(spacing: 8) {
                                Image(systemName: walking ? "figure.walk" : "arrow.triangle.turn.up.right.diamond")
                                Text(texts.route)
                            }
                            .frame(minHeight: 22)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityLabel(texts.routeLabel(name, walking: walking))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("lead-route")
                    } else {
                        // No route to a closed door: its hours are what is worth opening.
                        Button(action: action) {
                            Text(texts.showDetails).frame(minHeight: 22)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    if let call = row.pharmacy.phone.flatMap(Handoff.call).flatMap(URL.init(string:)) {
                        Button {
                            openURL(call)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "phone")
                                Text(texts.call)
                            }
                            .frame(minHeight: 22)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityLabel(texts.callLabel(name))
                    }
                }
                // Room above them, so the sheet's lowest place ends under the status line and not on a button's edge.
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The whole card is one press, behind what it shows: the texts let a touch through to
        // it, and the card's own buttons and the call in the old-hours line keep theirs.
        .background {
            Button(action: onOpen) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(PressedRowStyle(corner: 14))
            .padding(.horizontal, -10)
            .padding(.vertical, -6)
            .accessibilityLabel(texts.details(name))
            .accessibilityIdentifier(first ? "lead-card" : "card")
        }
    }

    private var plainStatus: Bool {
        if case .none = ehditko { true } else { false }
    }

    /// The status in words; or ehditkö, when the walk is known and closing is near.
    @ViewBuilder
    private var status: some View {
        switch ehditko {
        case .none:
            StatusLine(row: row, now: now)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        case .timeline(let arrives, let closes, let slackMin):
            EhditkoTimeline(
                arrive: texts.format.clock(Zone.clock(arrives, zone: row.pharmacy.zone)),
                closes: texts.format.clock(closingWall(closes)),
                slackMin: slackMin,
                tight: Ehditko.isTightSlack(slackMin: slackMin, walkMin: row.walk?.minutes ?? 0)
            )
        case .tooLate(let arrives, let closes):
            VStack(alignment: .leading, spacing: 2) {
                Text(texts.tooLate)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.soon)
                Text(texts.tooLateDetail(closes: texts.format.clockShort(closingWall(closes)), arrive: texts.format.clock(Zone.clock(arrives, zone: row.pharmacy.zone))))
                    .font(.subheadline)
                    .foregroundStyle(Palette.meta)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("too-late")
        }
    }

    private var name: String { row.pharmacy.name ?? texts.fallbackName }
    private var walking: Bool { Handoff.withinWalk(row.meters) }
    private var travel: Travel { texts.travel(row) }

    /// A closing time on the pharmacy's own clock. Midnight reads 24.00.
    private func closingWall(_ closes: Int) -> String {
        LocalMoment(now: now, instant: closes, zone: row.pharmacy.zone, closing: true).time
    }

    /// The street, and the town when the tile names one.
    private var address: String? {
        let parts = [row.pharmacy.street, row.pharmacy.city].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

/// Ehditkö as a line: when the walk ends, when the door closes, and the minutes between. The
/// slack is in the soon colour when it is tight: under five minutes, or under a fifth of the walk.
private struct EhditkoTimeline: View {
    let arrive: String
    let closes: String
    let slackMin: Int
    let tight: Bool

    @Environment(\.texts) private var texts
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if typeSize.isAccessibilitySize {
                // With the largest text sizes the line has no room: the same in words.
                Text(texts.arriveCloses(arrive, closes))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.ink)
            } else {
                HStack {
                    Text(texts.arrive)
                    Spacer(minLength: 12)
                    Text(texts.closes)
                }
                .font(.subheadline)
                .foregroundStyle(Palette.meta)
                HStack(spacing: 12) {
                    Text(arrive)
                    track
                    Text(closes)
                }
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
            }
            Text(texts.slack(slackMin))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tight ? Palette.soon : Palette.open)
                .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .center)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texts.timelineSpoken(arrive: arrive, closes: closes, slackMin: slackMin))
        .accessibilityIdentifier("ehditko-timeline")
    }

    /// From arriving, a ring in the action colour, to closing, a bar in the soon colour.
    private var track: some View {
        ZStack {
            Capsule()
                .fill(tight ? Palette.trackSoon : Palette.track)
                .frame(height: 4)
                .padding(.leading, 6)
                .padding(.trailing, 2)
            HStack(spacing: 0) {
                Circle()
                    .fill(Palette.sheet)
                    .overlay(Circle().strokeBorder(Palette.action, lineWidth: 3.5))
                    .frame(width: 14, height: 14)
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Palette.soon)
                    .frame(width: 4, height: 20)
            }
        }
        .frame(height: 28)
        .frame(minWidth: 40)
    }
}

/// One pharmacy of the list: glyph, name, status, distance. Pressing it opens its sheet, with the map above it.
private struct PharmacyRow: View {
    let row: Row
    let now: Int
    let selected: Bool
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
                        .font(.body)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    StatusLine(row: row, now: now)
                        .font(.subheadline)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if row.pharmacy.dispensing == false {
                        Text(texts.noPrescriptions)
                            .font(.footnote)
                            .foregroundStyle(Palette.meta)
                    }
                    // With the largest text sizes the distance goes under the status, so neither is squeezed.
                    if typeSize.isAccessibilitySize {
                        Text(travel.line)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                            .accessibilityLabel(travel.spoken)
                    }
                }
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: 12)
                    distance
                        .fixedSize()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(travel.spoken)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(selected ? Palette.selected : Color.clear)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Palette.hair).frame(height: 1).padding(.leading, 20 + glyphSize + 12)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(texts.showDetails)
        .accessibilityIdentifier("pharmacy-row")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The minutes on foot with the distance under them, or the straight-line distance alone.
    private var distance: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(travel.primary)
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.ink)
            if let meters = travel.distance {
                Text(meters)
                    .font(.footnote)
                    .foregroundStyle(Palette.meta)
            }
        }
        .monospacedDigit()
    }

    private var travel: Travel { texts.travel(row) }

    /// The name, with the street after it where the name alone doesn't tell pharmacies apart.
    private var name: Text {
        let title = Text(row.pharmacy.name ?? texts.fallbackName).fontWeight(.semibold).foregroundStyle(Palette.ink)
        guard row.showsStreet, let street = row.pharmacy.street else { return title }
        return Text("\(title) \(Text(street).foregroundStyle(Palette.meta))")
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
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            if let text {
                Text(text)
                    .font(.subheadline)
            }
        }
        .foregroundStyle(Palette.ink)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.soonTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Under the list: how the distances are measured, whose data it is and from when, 112, and whose project this is.
private struct SheetFooter: View {
    let fetched: Int?
    let onFoot: Bool

    @Environment(\.texts) private var texts

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(onFoot ? texts.distancesWalking : texts.distancesStraight)
            if let fetched {
                Text(texts.fetched(fetched))
            }
            if let licence = URL(string: "https://www.openstreetmap.org/copyright") {
                Link(texts.osm, destination: licence)
            }
            if let emergency = URL(string: "tel:112") {
                Link(texts.emergency, destination: emergency)
            }
            Text(texts.privacy)
            Text(texts.project)
        }
        .font(.footnote)
        .foregroundStyle(Palette.meta)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
