import SwiftUI

/// The sheet over the map: what is open right now, the pharmacy that leads, the others, the footer.
struct ResultsSheet: View {
    let listing: Listing
    let now: Int
    /// Set when a pharmacy is picked on the map: the list scrolls to its row, once.
    @Binding var scrollTarget: String?
    let onSelect: (Row) -> Void

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The country picked in the banner, kept on the device; empty while none has been picked.
    @AppStorage(HomeCountry.key) private var pickedHome = ""
    @State private var counterOpen = false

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
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 22)
                        .padding(.bottom, 14)

                    if model.positionIsApproximate {
                        Notice(title: texts.approximateTitle, body: texts.approximateBody)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 14)
                    }

                    if listing.isStale {
                        Notice(title: texts.staleTitle, body: listing.fetched.map { texts.staleBody(fetched: $0) })
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                    } else {
                        card
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                        // "Näytä apteekissa", under the card of the pharmacy it is for: only where the card has something to ask for.
                        if let guide, let card = guide.card, !card.formats.isEmpty {
                            CounterRow(inLanguage: guide.inLanguage(texts.language)) { counterOpen = true }
                                .padding(.horizontal, 20)
                                .padding(.top, 6)
                                .padding(.bottom, 8)
                        }
                    }

                    if abroad, let guidance {
                        CountryBanner(guidance: guidance, home: home, onHome: { pickedHome = $0 }, guide: guide, startsOpen: Self.bannerStartsOpen)
                            .padding(.horizontal, 20)
                            .padding(.top, 6)
                            .padding(.bottom, 8)
                    }

                    if !listing.others.isEmpty || listing.isStale {
                        HStack(alignment: .firstTextBaseline) {
                            Text(listing.isStale || listing.lead == nil || listing.leadIsFar ? texts.nearest : texts.others)
                                .font(.headline)
                                .foregroundStyle(Palette.ink)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 12)
                            Text(listing.onFoot ? texts.byWalking : texts.byStraight)
                                .font(.footnote)
                                .foregroundStyle(Palette.meta)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 6)

                        ForEach(listing.isStale ? listing.rows : listing.others) { row in
                            PharmacyRow(row: row, now: now, selected: row.id == model.selectedID) { onSelect(row) }
                                .id(row.id)
                        }
                    }

                    SheetFooter(fetched: listing.fetched, onFoot: listing.onFoot)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)
                        .padding(.bottom, 28)
                }
            }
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

    #if DEBUG
    private static var counterFormat: Guidance.Format? { DebugOptions.value("counter").flatMap(Guidance.Format.init(rawValue:)) }
    private static var bannerStartsOpen: Bool { DebugOptions.value("banner") == "open" }
    #else
    private static let counterFormat: Guidance.Format? = nil
    private static let bannerStartsOpen = false
    #endif

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(listing.isStale ? texts.resultsTitle : texts.openNow(listing.openCount))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("results-title")
                if let searchedAt = model.searchedAt {
                    // Around a searched place, the place's name: the distances are from there, not from the user.
                    Text(model.place.map { texts.placeUpdated($0.name, searchedAt) } ?? texts.updated(searchedAt))
                        .font(.footnote)
                        .foregroundStyle(Palette.meta)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("results-place")
                }
            }
            Spacer(minLength: 8)
            Button {
                model.openPlaceSearch()
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.body.weight(.semibold))
                    // The glyph stops growing where it would outgrow its circle.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 44, height: 44)
                    .overlay(Circle().strokeBorder(Palette.outline, lineWidth: 1.5))
            }
            .accessibilityLabel(texts.searchElsewhere)
            .accessibilityIdentifier("search-elsewhere")
            .disabled(model.isRefreshing)
            Button {
                Task { await model.refresh() }
            } label: {
                Group {
                    if model.isRefreshing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise").font(.body.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(Palette.outline, lineWidth: 1.5))
            }
            .accessibilityLabel(model.place == nil ? texts.refresh : texts.refreshPlace)
            .disabled(model.isRefreshing)
        }
    }

    /// The card: the nearest open pharmacy. When nothing nearby is open, the one that opens first, and 112.
    @ViewBuilder
    private var card: some View {
        if let lead = listing.lead {
            VStack(alignment: .leading, spacing: 14) {
                LeadCard(label: texts.nearestOpen, row: lead, now: now, ehditko: listing.ehditko, selected: lead.id == model.selectedID) { onSelect(lead) }
                // Too late for the one that is open: the next one a walk still reaches in time.
                if case .tooLate = listing.ehditko, let next = listing.nextOpen {
                    Rectangle().fill(Palette.hair).frame(height: 1)
                    LeadCard(label: texts.nextOpen, row: next, now: now, checked: false, selected: next.id == model.selectedID) { onSelect(next) }
                }
                if listing.leadIsFar, let first = listing.firstToOpen {
                    Rectangle().fill(Palette.hair).frame(height: 1)
                    LeadCard(label: texts.opensFirst, row: first, now: now, compact: true, selected: first.id == model.selectedID) { onSelect(first) }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if let first = listing.firstToOpen {
                    LeadCard(label: texts.opensFirst, row: first, now: now, selected: first.id == model.selectedID) { onSelect(first) }
                }
                EmergencyLink()
            }
        }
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
    let action: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title2) private var glyphSize: CGFloat = 24
    @ScaledMetric(relativeTo: .headline) private var compactGlyphSize: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.meta)
                .accessibilityAddTraits(.isHeader)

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

            if checked && !compact {
                CheckedLine(row: row, now: now)
            }

            if row.pharmacy.dispensing == false {
                Text(texts.noPrescriptions)
                    .font(.footnote)
                    .foregroundStyle(Palette.meta)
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
        .contentShape(Rectangle())
        .onTapGesture(perform: compact ? action : {})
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
