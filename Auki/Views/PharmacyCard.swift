import SwiftUI

// One pharmacy's card, as on the web. It stands in the results' sheet as the pharmacy that leads
// (`components/NearestOpenCard.tsx`), and a press on it opens it in full where it is, in the same
// sheet (`components/PharmacySheet.tsx`). Both have the same parts in the same order: the name,
// the street, how far, the status, the line of old hours, and one row of the main actions.

/// The row of main actions, the same in the card and in its details: the route in Apple's map
/// app, the call, and where the pharmacy's country has a stock search of its own, the medicine's
/// availability.
struct PharmacyActions: View {
    let row: Row
    /// The stock search of the pharmacy's country, and its words.
    let provider: Details.Medicine.Provider?
    let details: Details?
    /// The finger on the sheet: what presses here asks it first.
    let finger: SheetFinger
    /// What the touch tests find the route by: the card and its details are both in the sheet.
    var routeID = "route"
    let onMedicine: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL

    private var name: String { row.pharmacy.name ?? texts.fallbackName }
    private var walking: Bool { Handoff.withinWalk(row.meters) }

    var body: some View {
        ActionBar {
            if let route = URL(string: Handoff.appleDirections(to: row.pharmacy.position, walking: walking)) {
                ActionButton(icon: walking ? .walk : .directions, title: texts.route, sub: texts.appleIn, primary: true, external: true) {
                    finger.press { openURL(route) }
                }
                .accessibilityLabel("\(texts.routeLabel(name, walking: walking)), \(texts.appleIn)")
                .accessibilityIdentifier(routeID)
            }
            if let call = row.pharmacy.phone.flatMap(Handoff.call).flatMap(URL.init(string:)) {
                ActionButton(icon: .phone, title: texts.call) {
                    finger.press { openURL(call) }
                }
                .accessibilityLabel(texts.callLabel(name))
                .accessibilityIdentifier("call")
            }
            if let details, let provider {
                ActionButton(icon: .search, title: details.medicine.texts.short(texts.language)) {
                    finger.press(onMedicine)
                }
                .accessibilityLabel("\(details.medicine.texts.title(texts.language)) \(provider.texts.site(texts.language))")
                .accessibilityIdentifier("medicine")
            }
        }
    }
}

/// How far a pharmacy is, large, with the distance under it.
struct CardTravel: View {
    let travel: Travel
    /// In the details the line under it is a shade darker.
    var full = false

    var body: some View {
        VStack(alignment: .trailing, spacing: full ? 4 : 5) {
            Text(travel.primary)
                .type(.xxl, 750, line: 1, digits: true, tracking: -0.015)
                .foregroundStyle(Palette.ink)
            Text(travel.secondary)
                .type(.s, digits: !full)
                .foregroundStyle(full ? Palette.ink2 : Palette.meta)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(travel.spoken)
    }
}

/// The card of the pharmacy the results lead with: "Lähin auki nyt". A press anywhere on its head
/// that is not a control of its own opens it in full, and the chevron says so.
struct LeadCard: View {
    let label: String
    let row: Row
    /// The street, and the town when it is not the one the results are named by.
    let address: String?
    let now: Int
    var ehditko: Ehditko.Answer = .none
    /// What lies nearer, or another line that belongs to the status.
    var context: [String] = []
    /// The main actions: none for a pharmacy whose door will be locked or is.
    var showsActions = true
    let provider: Details.Medicine.Provider?
    let details: Details?
    let finger: SheetFinger
    /// Everything else that can be done, as rows of a list.
    var rows: [GroupRow] = []
    /// The rows must be seen first: the duty lookup, the way back from a picked pharmacy.
    var keepsRows = false
    /// The way to the list lies over the rows.
    var coversRows = false
    /// The first card of the sheet: its head is what the sheet shows at its lowest place.
    var first = true
    let onOpen: () -> Void
    let onMedicine: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title3) private var glyphSize: CGFloat = 24

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            opener
                .ends(first && rows.isEmpty && !showsActions && !tooLate ? .card : nil)
            if tooLate {
                late
                    .ends(first ? .card : nil)
            } else if showsActions {
                PharmacyActions(row: row, provider: provider, details: details, finger: finger, routeID: first ? "lead-route" : "next-route", onMedicine: onMedicine)
                    .ends(first ? .card : nil)
            }
            if !rows.isEmpty {
                RowGroup(rows: rows)
                    .ends(first ? (showsActions || tooLate ? .rows : .card) : nil)
                    .ends(first && keepsRows ? .keep : nil)
                    .accessibilityHidden(coversRows)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The head: one press

    private var opener: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(label)
                .type(.m, 650, line: 1.5)
                .foregroundStyle(Palette.ink2)
                .accessibilityAddTraits(.isHeader)
                .allowsHitTesting(false)
            head
                .accessibilityElement(children: .combine)
                .allowsHitTesting(false)
                .ends(first && !plainStatus ? .head : nil)
            if plainStatus {
                // At the sheet's lowest place the head shows with its status under it, when that is one line.
                StatusLine(row: row, now: now)
                    .type(.body, 650, line: 1.4)
                    .fixedSize(horizontal: false, vertical: true)
                    .allowsHitTesting(false)
                    .ends(first ? .head : nil)
                    .padding(.top, -4)
            }
            if case .timeline(let arrives, let closes, let slackMin) = ehditko {
                EhditkoTimeline(
                    arrive: texts.format.clock(Zone.clock(arrives, zone: row.pharmacy.zone)),
                    closes: texts.format.clock(closingWall(closes)),
                    slackMin: slackMin,
                    tight: Ehditko.isTightSlack(slackMin: slackMin, walkMin: row.walk?.minutes ?? 0)
                )
                .allowsHitTesting(false)
            }
            // Under the status line, or under the timeline in its place. Its call link is its own press.
            if !tooLate {
                CheckedLine(row: row, now: now)
                    .padding(.top, -10)
            }
            if row.pharmacy.dispensing == false {
                contextLine(texts.noPrescriptions)
            }
            ForEach(context, id: \.self) { contextLine($0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The head is one press, behind what it shows: the texts let a touch through to it.
        .background {
            Button(action: onOpen) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(PressedRowStyle(corner: WebRadius.chip))
            .padding(-8)
            .accessibilityLabel(texts.details(name))
            .accessibilityIdentifier(first ? "lead-card" : "card")
        }
    }

    private func contextLine(_ text: String) -> some View {
        Text(text)
            .type(.m, line: 1.45)
            .foregroundStyle(Palette.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
    }

    private var head: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                CrossGlyph(kind: row.glyph, size: glyphSize)
                    .padding(.top, 3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .type(.l, 650, line: 1.2)
                        .foregroundStyle(Palette.ink)
                    if let address {
                        Text(address)
                            .type(.m, line: 1.5)
                            .foregroundStyle(Palette.meta)
                    }
                    // With the largest text sizes the distance goes under the name, so neither is squeezed.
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
                    CardTravel(travel: travel)
                }
            }
            Icon(.chevron)
                .foregroundStyle(Palette.ink2)
                .padding(.trailing, -4)
        }
    }

    // MARK: Too late: a calm warning

    private var late: some View {
        VStack(alignment: .leading, spacing: 0) {
            if case .tooLate(let arrives, let closes) = ehditko {
                Text(texts.tooLate)
                    .type(.body, 650, line: 1.5)
                    .foregroundStyle(Palette.soon)
                Text(texts.tooLateDetail(closes: texts.format.clockShort(closingWall(closes)), arrive: texts.format.clock(Zone.clock(arrives, zone: row.pharmacy.zone))))
                    .type(.m, line: 1.5)
                    .foregroundStyle(Palette.ink2)
            }
            CheckedLine(row: row, now: now)
                .padding(.top, 2)
            // No route to a door that will be locked by then: a call can ask them to wait.
            if let call = row.pharmacy.phone.flatMap(Handoff.call).flatMap(URL.init(string:)) {
                LineButton(icon: .phone, title: texts.call) { finger.press { openURL(call) } }
                    .accessibilityLabel(texts.callLabel(name))
                    .accessibilityIdentifier("call")
                    .padding(.top, 12)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("too-late")
        .padding(.top, -4)
    }

    private var tooLate: Bool {
        if case .tooLate = ehditko { true } else { false }
    }

    private var plainStatus: Bool {
        if case .none = ehditko { true } else { false }
    }

    private var name: String { row.pharmacy.name ?? texts.fallbackName }
    private var travel: Travel { texts.travel(row) }

    /// A closing time on the pharmacy's own clock. Midnight reads 24.00.
    private func closingWall(_ closes: Int) -> String {
        LocalMoment(now: now, instant: closes, zone: row.pharmacy.zone, closing: true).time
    }
}

/// A second pharmacy the card names, under a rule: the next one open when the walk to the first
/// ends too late, or the one that opens first under a far one that is open.
struct SecondCard: View {
    let label: String
    let row: Row
    let now: Int
    /// "Seuraava auki" has the main actions of its own, and a name as large as the card's; "Avautuu ensimmäisenä" is a block of the list's size.
    let promoted: Bool
    let provider: Details.Medicine.Provider?
    let details: Details?
    let finger: SheetFinger
    let onOpen: () -> Void
    let onMedicine: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title3) private var largeGlyph: CGFloat = 24
    @ScaledMetric(relativeTo: .body) private var smallGlyph: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: promoted ? 12 : 10) {
            Text(label)
                .type(.m, 650, line: 1.5)
                .foregroundStyle(Palette.ink2)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 12) {
                CrossGlyph(kind: row.glyph, size: promoted ? largeGlyph : smallGlyph)
                    .padding(.top, promoted ? 3 : 2)
                    .frame(width: largeGlyph)
                VStack(alignment: .leading, spacing: 2) {
                    title
                    StatusLine(row: row, now: now)
                        .type(.m, line: 1.4)
                    if typeSize.isAccessibilitySize {
                        Text(travel.line).type(.b, 650).foregroundStyle(Palette.ink)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize { RowTravel(travel: travel) }
            }
            .accessibilityElement(children: .combine)
            .allowsHitTesting(false)
            .background {
                Button(action: onOpen) { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(PressedRowStyle(corner: WebRadius.chip))
                    .padding(-8)
                    .accessibilityLabel(texts.details(row.pharmacy.name ?? texts.fallbackName))
                    .accessibilityIdentifier("card")
            }
            if promoted {
                PharmacyActions(row: row, provider: provider, details: details, finger: finger, routeID: "next-route", onMedicine: onMedicine)
            }
        }
        .padding(.top, 14)
        .overlay(alignment: .top) { Rectangle().fill(Palette.hair2).frame(height: 1) }
    }

    private var travel: Travel { texts.travel(row) }

    private var title: some View {
        Group {
            if !promoted, let street = row.pharmacy.street {
                Text("\(Text(row.pharmacy.name ?? texts.fallbackName)) \(Text(street).foregroundStyle(Palette.ink2).fontWeight(.regular))")
            } else {
                Text(row.pharmacy.name ?? texts.fallbackName)
            }
        }
        .type(promoted ? .l : .body, 650, line: promoted ? 1.2 : 1.3)
        .foregroundStyle(Palette.ink)
    }
}

/// How far a pharmacy of the list is: the minutes, and the distance under them.
struct RowTravel: View {
    let travel: Travel

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(travel.primary)
                .type(.l, 700, line: 1.15, digits: true)
                .foregroundStyle(Palette.ink)
            if let meters = travel.distance {
                Text(meters)
                    .type(.s, digits: true)
                    .foregroundStyle(Palette.meta)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(travel.spoken)
    }
}

/// Ehditkö as a line: when the walk ends, when the door closes, and the minutes between. The
/// slack is in the soon colour when it is tight: under five minutes, or under a fifth of the walk.
struct EhditkoTimeline: View {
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
                    .type(.body, 650)
                    .foregroundStyle(Palette.ink)
            } else {
                HStack(spacing: 12) {
                    Text(texts.arrive)
                    Spacer(minLength: 0)
                    Text(texts.closes)
                }
                .type(.s)
                .foregroundStyle(Palette.meta)
                HStack(spacing: 12) {
                    Text(arrive)
                    track
                    Text(closes)
                }
                .type(.xl, 700, line: 1, digits: true, tracking: -0.01)
                .foregroundStyle(Palette.ink)
            }
            Text(texts.slack(slackMin))
                .type(.s, 650)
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
                    .fill(Palette.surface)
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
