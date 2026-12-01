import MapKit
import SwiftUI

/// The results: the map, a bar over it that says where and when, and over the map's lower part
/// one sheet, as on the web. It holds the nearest open pharmacy's card and, after it, the others;
/// and when a pharmacy is opened, its details in their place. The sheet has four places for the
/// results: the card's head alone, the card with "Muut lähellä" under it, and the list, as on the
/// web; and between the last two, half the screen, as in Apple's Maps. A pharmacy's details have
/// two: with the map above them, and fully up.
struct ResultsView: View {
    @Environment(SearchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    /// Where the sheet rests with the results in it.
    enum Rest: Equatable {
        /// The head of the card: the most map.
        case peek
        /// The card, with the way to the others under it. Where the results start.
        case card
        /// Half the screen: the card and the first of the others, with the map above them. Where
        /// the card's own place is about there, there is no such place (`SheetFold.stopsAtHalf`).
        case half
        /// Fully up: the list.
        case list
    }

    /// Where the sheet rests with a pharmacy's details in it.
    enum DetailsRest: Equatable {
        /// Pulled down as far as the results go: the details are on their way out.
        case down
        /// Under the main actions, or the hours and the contacts where they fit, with the map above.
        case fold
        /// Fully up.
        case full
    }

    @State private var now = AppClock.now()
    /// Where the sheet stands, as the system says: changing it draws nothing (`SheetStand`).
    @State private var stand = SheetStand(rest: ResultsView.startRest, details: ResultsView.startDetails)
    /// The place the results are drawn for. It follows the sheet once that is at rest.
    @State private var rest: Rest = ResultsView.startRest
    /// The same of a pharmacy's details.
    @State private var detailsRest: DetailsRest = ResultsView.startDetails
    /// Counted up when the app itself asks the sheet to another place: the system is told by the view being drawn.
    @State private var asked = 0
    /// Where the results' sections end, as the sheet last measured them (`SheetFold`).
    @State private var ends: [SheetFold.Section: CGFloat] = [:]
    /// The same of a pharmacy's details, and whose they are.
    @State private var detailsEnds: (id: String, ends: [SheetFold.Section: CGFloat])?
    @State private var sheetShown = true
    /// True while the picked pharmacy's details are in the sheet. Closed, the pharmacy stays picked.
    @State private var detailsShown = false
    /// Set by a press on the card: the pharmacy's details then open fully up.
    @State private var opensInFull = false
    /// The pharmacy the details were last opened for: what a pick from outside is told by.
    @State private var lastPickedID: String?
    /// A pharmacy the map is to show once its details have been measured, and so how much of the map they leave.
    @State private var toReveal: Row?
    /// What the map is asked to look at.
    @State private var look: MapLook?
    #if DEBUG
    /// The first pick of a launch with `-details closed` leaves its details closed.
    @State private var debugPick = true
    #endif

    var body: some View {
        let _ = asked
        let listing = model.listing(at: now)
        let opened = detailsShown ? listing.all.first { $0.id == model.selectedID } : nil
        GeometryReader { geometry in
            let screen = geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom
            let inset = geometry.safeAreaInsets.bottom
            let heights = SheetFold.heights(ends: ends, screen: screen, inset: inset)
            let half = SheetFold.stopsAtHalf(card: heights.card, screen: screen, inset: inset)
            // Nil until the details are measured, in the same moment they are drawn: the sheet stands where it did until
            // then. From one pharmacy to the next, the last one's until the new one's are there.
            let fold = opened.flatMap { _ in detailsEnds.map { SheetFold.details(ends: $0.ends, screen: screen, inset: inset) } }
            PharmacyMap(
                listing: listing, now: now, selectedID: model.selectedID, look: look,
                // What the sheet covers is not map to look at: framing and the map's own buttons stay above it.
                cover: MapCover(
                    height: fold ?? (rest == .half && half ? SheetFold.half(screen: screen, inset: inset) : rest == .peek ? heights.peek : heights.card),
                    details: fold != nil, measured: !ends.isEmpty
                ),
                onSelect: select,
                onBare: closeFromMap
            )
                .equatable()
                // The card grew to about half the screen while the sheet stood there: it stands at its
                // card now, and stays there when the card is smaller again.
                .onChange(of: half) {
                    guard !half, stand.rest == .half else { return }
                    stand.move(to: .card)
                    if rest == .half { rest = .card }
                }
                // The details are measured: the map knows how much of it they cover.
                .onChange(of: detailsEnds?.id) {
                    guard let row = toReveal, row.id == model.selectedID, row.id == detailsEnds?.id else { return }
                    toReveal = nil
                    reveal(row)
                }
                // Where the results are from, how many are open, and the ways to another place and to new results.
                .safeAreaInset(edge: .top, spacing: 0) {
                    ResultsBar(listing: listing)
                        .padding(.horizontal, 12)
                        .padding(.top, 4)
                        .padding(.bottom, 6)
                }
                .sheet(isPresented: $sheetShown) {
                    ResultsSheet(
                        listing: listing, now: now, rest: rest, selectedID: model.selectedID,
                        opened: opened, openedInFull: detailsRest == .full,
                        places: heights, cardHeight: heights.card + inset,
                        onSelect: select,
                        onOpen: open,
                        onClose: close,
                        onNearest: backToNearest,
                        onExpand: { go(to: .list) },
                        onGrabber: { grabber(half: half) },
                        onScroller: { details, scroll in
                            if details { stand.detailsToTop = scroll } else { stand.toTop = scroll }
                        },
                        onMeasure: measured
                    )
                        .equatable()
                        .presentationDetents(places(heights, fold: fold, half: half), selection: detent(heights, fold: fold, half: half))
                        // Wherever the map shows above the sheet, it can be used.
                        .presentationBackgroundInteraction(.enabled(upThrough: fold.map { .height($0) } ?? (half ? .medium : .height(heights.card))))
                        // The app draws the grabber itself, so that it is seen in both themes (`SheetGrabber`).
                        .presentationDragIndicator(.hidden)
                        .presentationBackground(Palette.sheet)
                        // A finger on the content moves the sheet first: the content scrolls only once the sheet is fully up.
                        .presentationContentInteraction(.resizes)
                        .interactiveDismissDisabled()
                }
        }
        .ignoresSafeArea(.keyboard)
        .onAppear { frame(listing) }
        .onChange(of: model.searchedAt) { frame(model.listing(at: now)) }
        .onChange(of: model.selectedID) { _, new in
            if let new {
                // Picked by a press, its details are on their way already.
                if lastPickedID != new, let row = model.listing(at: now).all.first(where: { $0.id == new }) { pick(row) }
            } else {
                detailsShown = false
            }
        }
        // Back from the background: what was on screen may be hours old. Read the clock at once.
        .onChange(of: scenePhase) { if scenePhase == .active { now = AppClock.now() } }
        .task {
            // The statuses turn with the clock: once at every full minute, without a new search.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60 - AppClock.now() % 60))
                now = AppClock.now()
            }
        }
    }

    private func measured(_ details: String?, _ new: [SheetFold.Section: CGFloat]) {
        if let details {
            if detailsEnds?.id != details || detailsEnds?.ends != new { detailsEnds = (details, new) }
        } else if new != ends {
            ends = new
        }
    }

    /// The sheet's place as the system's detent, and back: the heights are measured, and change
    /// with the card (a timeline that appears, a larger text size), while the place stays.
    ///
    /// The system sets this the moment a finger lets the sheet go, as its spring begins. Nothing
    /// is drawn then: the views are drawn for the new place when the sheet has come to rest in it.
    private func detent(_ heights: SheetFold.Places, fold: CGFloat?, half: Bool) -> Binding<PresentationDetent> {
        Binding(
            get: {
                if let fold {
                    switch stand.details {
                    case .down: return .height(heights.peek)
                    case .fold: return .height(fold)
                    case .full: return .large
                    }
                }
                return switch stand.rest {
                case .peek: .height(heights.peek)
                case .card: .height(heights.card)
                // Half the screen is no place any more, as when the card grew: the sheet stands at its card.
                case .half: half ? .medium : .height(heights.card)
                case .list: .large
                }
            },
            set: { place in
                if fold != nil {
                    stand.move(details: place == .large ? .full : place == .height(heights.peek) ? .down : .fold)
                    stand.whenAtRest {
                        if stand.details == .down {
                            // Let go at the lowest place: the details have gone, and the pharmacy's card is what the sheet holds.
                            stand.move(to: .peek)
                            rest = .peek
                            detailsShown = false
                        } else {
                            detailsRest = stand.details
                        }
                    }
                    return
                }
                stand.move(to: place == .large ? .list : place == .medium ? .half : place == .height(heights.peek) ? .peek : .card)
                stand.whenAtRest { rest = stand.rest }
            }
        )
    }

    private func places(_ heights: SheetFold.Places, fold: CGFloat?, half: Bool) -> Set<PresentationDetent> {
        if let fold { return [.height(heights.peek), .height(fold), .large] }
        let always: Set<PresentationDetent> = [.height(heights.peek), .height(heights.card), .large]
        return half ? always.union([.medium]) : always
    }

    /// The app's own way of moving the sheet with the results in it: a press.
    private func go(to place: Rest) {
        guard place != stand.rest else { return }
        stand.move(to: place)
        stand.whenAtRest { rest = stand.rest }
        asked += 1
    }

    private func go(details place: DetailsRest) {
        guard place != stand.details else { return }
        stand.move(details: place)
        stand.whenAtRest { detailsRest = stand.details }
        asked += 1
    }

    private func grabber(half: Bool) {
        if detailsShown {
            go(details: stand.details == .full ? .fold : .full)
        } else {
            go(to: stand.rest.next(half: half))
        }
    }

    /// A pharmacy picked from a row or the map: its details open with the map above them, and the
    /// map moves only if the pharmacy would be hidden.
    private func select(_ row: Row) { pick(row) }

    private func pick(_ row: Row) {
        let another = !detailsShown || model.selectedID != row.id
        lastPickedID = row.id
        if model.selectedID != row.id { model.selectedID = row.id }
        showDetails(another: another)
        if another, detailsShown {
            toReveal = row
        } else {
            reveal(row)
        }
    }

    /// A press on the card: its pharmacy's details fully up, in the card's own place. The card has
    /// the route and the call already: what it lacks is everything else.
    private func open(_ row: Row) {
        opensInFull = true
        pick(row)
    }

    /// The picked pharmacy's details take the results' place: with the map above them, or fully up
    /// from a press on the card. Another pharmacy's, as "Seuraava auki", come with the map above them too.
    private func showDetails(another: Bool) {
        #if DEBUG
        // `-details closed`: the pick of `-select` is shown as it is with its details closed.
        if DebugOptions.value("details") == "closed", debugPick {
            debugPick = false
            return
        }
        #endif
        if another || opensInFull || stand.details == .down {
            let place: DetailsRest = opensInFull ? .full : Self.startDetails
            stand.move(details: place)
            stand.cancelWaiting()
            detailsRest = place
        }
        opensInFull = false
        if !detailsShown { detailsEnds = nil }
        detailsShown = true
    }

    /// Closed from the details themselves, the sheet shows what it showed before them.
    private func close() {
        detailsShown = false
        stand.cancelWaiting()
        rest = stand.rest
    }

    /// A press on bare map, off every marker, while a pharmacy's details are open: they close, as
    /// with a pull down, and the results are at their card. The pharmacy stays picked, and the map stands still.
    private func closeFromMap() {
        guard detailsShown else { return }
        if stand.rest == .list || stand.rest == .half { stand.move(to: .card) }
        close()
    }

    /// "Palaa lähimpään auki olevaan": nothing is picked any more, and the map shows the position
    /// and the nearest one again, with its route.
    private func backToNearest() {
        model.selectedID = nil
        detailsShown = false
        go(to: .card)
        frame(model.listing(at: now))
    }

    /// The map shows the pharmacy above the sheet: it moves only if it must.
    private func reveal(_ row: Row) {
        look = MapLook(after: look, at: .pharmacy(row.pharmacy.position))
    }

    /// The first view of new results: the position and the pharmacy that leads.
    private func frame(_ listing: Listing) {
        let target = listing.lead ?? listing.firstToOpen ?? listing.rows.first
        look = MapLook(after: look, at: .results([model.position, target?.pharmacy.position].compactMap { $0 }))
    }

    private static var startRest: Rest {
        #if DEBUG
        switch DebugOptions.value("detent") {
        case "peek": return .peek
        case "half": return .half
        case "large", "list": return .list
        default: break
        }
        #endif
        return .card
    }

    private static var startDetails: DetailsRest {
        #if DEBUG
        if DebugOptions.value("detail") == "large" { return .full }
        #endif
        return .fold
    }
}

extension ResultsView.Rest {
    /// Where a press on the grabber takes the sheet: one place up, and from the list down to the card.
    func next(half: Bool) -> Self {
        switch self {
        case .peek: .card
        case .card: half ? .half : .list
        case .half: .list
        case .list: .card
        }
    }
}

/// Where the sheet stands, with the results in it and with a pharmacy's details. It is kept where
/// changing it draws nothing: the system says a sheet's new place at the moment the finger lets it
/// go, and what is drawn for that then is drawn in the first frames of the sheet's spring, and
/// holds them up.
@MainActor
final class SheetStand {
    private(set) var rest: ResultsView.Rest
    private(set) var details: ResultsView.DetailsRest
    /// Scrolls the results to their card, so that the sheet doesn't rest with the middle of the list in it.
    var toTop: (() -> Void)?
    /// The same for a pharmacy's details.
    var detailsToTop: (() -> Void)?
    private var waiting: Task<Void, Never>?
    /// The wait for the spring. A test gives its own, and says when it ends.
    private let spring: @Sendable () async -> Void

    /// As long as the system's spring takes: 0.4 s to within half a point, measured.
    nonisolated static let settle = 0.5

    init(rest: ResultsView.Rest, details: ResultsView.DetailsRest, spring: @escaping @Sendable () async -> Void = { try? await Task.sleep(for: .seconds(SheetStand.settle)) }) {
        self.rest = rest
        self.details = details
        self.spring = spring
    }

    func move(to place: ResultsView.Rest) {
        if rest == .list, place != .list { toTop?() }
        rest = place
    }

    func move(details place: ResultsView.DetailsRest) {
        if details == .full, place != .full { detailsToTop?() }
        details = place
    }

    /// What is drawn for the new place, once the sheet stands in it. A sheet that is moved again meanwhile is waited for anew.
    func whenAtRest(_ draw: @escaping @MainActor () -> Void) {
        waiting?.cancel()
        waiting = Task {
            await spring()
            if !Task.isCancelled { draw() }
        }
    }

    /// What was to be drawn is not any more: the app has moved the sheet itself, and drawn it.
    func cancelWaiting() {
        waiting?.cancel()
        waiting = nil
    }
}

/// The bar over the map, as the web's: the app's mark; the place the results are from, with the
/// way to another place; how many are open and at what time that was true; and "Päivitä".
private struct ResultsBar: View {
    let listing: Listing

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.colorScheme) private var colorScheme

    private var place: String { listing.place(searched: model.place?.name, in: texts.language) ?? texts.nearYou }

    /// How many are open and at what time that was true. Where pharmacies take turns, closed doors
    /// all around don't mean that nothing is open, and the bar doesn't say so.
    private func line(_ searchedAt: Int) -> String {
        if listing.isStale { return texts.updated(searchedAt) }
        let country = (listing.lead ?? listing.firstToOpen ?? listing.rows.first)?.pharmacy.country
        let rotates = country.flatMap { Guidance.bundled?.details?.duty.countries[$0]?.rotates } ?? false
        if rotates, listing.dutyPlace == .lead, listing.openCount == 0, !listing.leadIsFar { return texts.dutyMayBeOpen }
        return texts.openAt(listing.openCount, searchedAt)
    }

    var body: some View {
        HStack(spacing: 10) {
            AppMark(size: 30)
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    model.openPlaceSearch()
                } label: {
                    HStack(spacing: 6) {
                        Text(place)
                            .type(.b, 650, line: 1.2)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                        // The colour of things that can be pressed: the glyph is what says the name is a button.
                        Icon(.search, size: 18)
                            .foregroundStyle(Palette.link)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(texts.searchElsewhere)
                .accessibilityValue(place)
                .accessibilityIdentifier("search-elsewhere")
                .disabled(model.isRefreshing)
                if let searchedAt = model.searchedAt {
                    Text(line(searchedAt))
                        .type(.bar, line: 1.3)
                        .foregroundStyle(Palette.meta)
                        .lineLimit(1)
                        .accessibilityIdentifier("results-title")
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            // The whole of the bar's left side is the way to another place, not the name's letters alone.
            .contentShape(Rectangle())
            .onTapGesture { if !model.isRefreshing { model.openPlaceSearch() } }

            Button {
                Task { await model.refresh() }
            } label: {
                Group {
                    if model.isRefreshing {
                        ProgressView()
                    } else {
                        Icon(.refresh)
                            .foregroundStyle(Palette.link)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(model.place == nil ? texts.refresh : texts.refreshPlace)
            .accessibilityIdentifier("refresh")
            .disabled(model.isRefreshing)
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .background(Palette.float, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        // The web's `--shadow-float`: two soft shadows by day, a hairline and a deeper one in the dark.
        .overlay { if colorScheme == .dark { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Palette.hair, lineWidth: 1) } }
        .shadow(color: colorScheme == .dark ? .black.opacity(0.35) : Palette.navy.opacity(0.1), radius: colorScheme == .dark ? 12 : 9, y: colorScheme == .dark ? 8 : 6)
        .shadow(color: colorScheme == .dark ? .clear : Palette.navy.opacity(0.14), radius: 1, y: 1)
        .tint(Palette.action)
    }
}

/// What the map is asked to look at. Each asking has a number of its own, so that asking for the same again counts.
struct MapLook: Equatable {
    enum Target: Equatable {
        /// New results: the position, and the pharmacy that leads.
        case results([LatLon])
        /// A pharmacy whose details are in the sheet: in view above it.
        case pharmacy(LatLon)
    }

    let number: Int
    let target: Target

    init(after last: MapLook?, at target: Target) {
        number = (last?.number ?? 0) + 1
        self.target = target
    }
}

/// What the sheet covers of the map, from the bottom of its safe area up.
struct MapCover: Equatable {
    var height: CGFloat
    /// True when a pharmacy's details are what covers it.
    var details: Bool
    /// False until the results' sheet has been measured for the first time.
    var measured: Bool
}

/// What the map knows of itself without being drawn again for it: changing none of this draws anything.
private final class MapSight {
    var camera: MapCamera?
    /// The map's safe area on the screen: what the bar and the sheets leave of it.
    var window: CGRect = .zero
    /// When the results were last framed.
    var framed = Date.distantPast
}

/// The map: Apple's, with the pharmacies as the app's own markers and the device's position as the system draws it.
///
/// It is drawn again only when what it shows changes (`Equatable`, below): where a sheet is
/// and where the user has panned to are not that.
private struct PharmacyMap: View {
    let listing: Listing
    let now: Int
    let selectedID: String?
    let look: MapLook?
    let cover: MapCover
    let onSelect: (Row) -> Void
    /// A tap on bare map, off every marker.
    let onBare: () -> Void

    @State private var camera: MapCameraPosition = .automatic
    /// The room the map keeps free under it. It follows `cover`, with the camera moved as much the other way (`hold`).
    @State private var room: CGFloat?
    @State private var sight = MapSight()
    /// When the nearest open pharmacy's halo first appeared on these results (`Halo`).
    @State private var haloSince: Date?

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let haloed = RouteLine.halo(in: listing)
        MapReader { proxy in
            Map(position: $camera) {
                // The walking route, under every marker: its glow first, then the line.
                if let position = model.position, let target = RouteLine.target(in: listing, selectedID: selectedID), let path = target.walk?.path {
                    let line = RouteLine.line(from: position, path: path, to: target.pharmacy.position).map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
                    ForEach(RouteStroke.layers(dark: colorScheme == .dark)) { layer in
                        MapPolyline(coordinates: line)
                            .stroke(layer.color, style: StrokeStyle(lineWidth: layer.width, lineCap: .round, lineJoin: .round))
                    }
                }
                UserAnnotation()
                // A searched place is where the distances are measured from: not where the user is.
                if let place = model.place {
                    Marker(place.name, systemImage: "mappin", coordinate: CLLocationCoordinate2D(latitude: place.position.lat, longitude: place.position.lon))
                        .tint(Palette.action)
                }
                ForEach(markers) { row in
                    Annotation(row.pharmacy.name ?? texts.fallbackName, coordinate: CLLocationCoordinate2D(latitude: row.pharmacy.lat, longitude: row.pharmacy.lon), anchor: .center) {
                        MapMarker(kind: row.glyph, selected: row.id == selectedID)
                            // To VoiceOver and Switch Control it is a button of its own, which picks the pharmacy.
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(row.pharmacy.name ?? texts.fallbackName), \(texts.status(row.status, zone: row.pharmacy.zone, now: now)), \(texts.travel(row).spoken)")
                            .accessibilityAddTraits(row.id == selectedID ? [.isButton, .isSelected] : .isButton)
                            .accessibilityIdentifier(row.id == selectedID ? "marker-picked" : "marker")
                            .accessibilityAction { onSelect(row) }
                            // The nearest open pharmacy's halo, behind its own marker, as the web's: MapKit
                            // stacks annotations at one coordinate in no set order, so a halo of its own could lie over it.
                            .background {
                                if row.id == haloed?.id { Halo(soon: row.glyph == .soon, since: $haloSince) }
                            }
                            // No touch is the marker's: a finger that lands on one pans and pinches the
                            // map as anywhere else, and a tap is read by the map, below (`MarkerPick`).
                            .allowsHitTesting(false)
                    }
                    .annotationTitles(row.id == selectedID ? .automatic : .hidden)
                }
            }
            // Apple's own points of interest would put a second, unexplained set of pharmacy signs on the map.
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .mapControls {
                MapUserLocationButton()
                MapCompass()
                MapScaleView()
            }
            // A tap on a marker's disc picks its pharmacy. The map reads the tap, so nothing lies over it to take a touch.
            .onTapGesture { point in
                let shown = markers.compactMap { row in
                    proxy.convert(CLLocationCoordinate2D(latitude: row.pharmacy.lat, longitude: row.pharmacy.lon), to: .local).map {
                        MarkerPick.Marker(id: row.id, centre: $0, selected: row.id == selectedID)
                    }
                }
                if let id = MarkerPick.marker(at: point, among: shown), let row = markers.first(where: { $0.id == id }) {
                    onSelect(row)
                } else if MarkerPick.isOff(point, among: shown) {
                    onBare()
                }
            }
            .onMapCameraChange(frequency: .continuous) { sight.camera = $0.camera }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { sight.window = $0 }
            .safeAreaPadding(.bottom, room ?? cover.height)
            .onChange(of: Aim(cover: cover, look: look)) { old, new in move(from: old, to: new, proxy) }
            .accessibilityLabel(texts.map)
            // The route it draws, said: VoiceOver can't see a line.
            .accessibilityValue(routeTarget.map { texts.routeOnMap($0.pharmacy.name ?? texts.fallbackName) } ?? "")
        }
        .overlay(alignment: .topLeading) {
            // The pharmacies are OpenStreetMap's, whatever the map under them is.
            Text(texts.osm)
                .font(.caption2)
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.leading, 12)
                .padding(.top, 4)
                // Drawn over the map, and no part of it: a finger on it is on the map.
                .allowsHitTesting(false)
        }
    }

    /// What the sheets cover and what the map is asked to look at, which change in one go when a pharmacy opens.
    private struct Aim: Equatable {
        var cover: MapCover
        var look: MapLook?
    }

    /// The map keeps its controls and its legal label above the sheets, and moves only for what
    /// it is asked to look at.
    ///
    /// MapKit moves the map whenever the room under it changes: it centres it anew in what is
    /// left. So with a new room the camera is moved as much the other way, in the same update, and
    /// the map stands still. A map the user has panned MapKit leaves alone, and so does this.
    private func move(from old: Aim, to new: Aim, _ proxy: MapProxy) {
        let before = room ?? old.cover.height, after = new.cover.height
        let asked = new.look == old.look ? nil : new.look?.target

        if case .results(let points) = asked {
            // New results: framed in the room there is, which MapKit fits by itself.
            room = after
            sight.framed = .now
            if let position = MapFraming.position(around: points) { turn(to: position) }
            return
        }

        // What will show of the map, and the camera that shows it as it is now.
        var window = sight.window
        window.size.height -= after - before
        let toDetails = old.cover.details != new.cover.details
        let justFramed = !old.cover.measured || Date.now.timeIntervalSince(sight.framed) < 1.5
        if after != before {
            let following = camera.followsUserLocation && !toDetails
            // Results just framed, and their sheet only now measured: the framing follows the sheet.
            let refits = justFramed && !toDetails && asked == nil
            if !camera.positionedByUser, !following, !refits, let held = cameraCentred(at: CGPoint(x: window.midX, y: window.midY), proxy) { camera = .camera(held) }
            room = after
        }

        guard case .pharmacy(let position) = asked else { return }
        let target: MapCameraPosition?
        switch answer(for: position, in: window, proxy) {
        case .stays:
            target = nil
        case .pans(let shift):
            target = cameraCentred(at: CGPoint(x: window.midX - shift.width, y: window.midY - shift.height), proxy).map { .camera($0) }
        case .frames:
            target = MapFraming.position(around: [model.position, position].compactMap { $0 })
        }
        // After the room's own update, so that the one movement the map makes is this one.
        if let target { Task { turn(to: target) } }
    }

    private func answer(for pharmacy: LatLon, in window: CGRect, _ proxy: MapProxy) -> MapMove.Answer {
        func point(_ place: LatLon) -> CGPoint? { proxy.convert(CLLocationCoordinate2D(latitude: place.lat, longitude: place.lon), to: .global) }
        guard let spot = point(pharmacy) else { return .frames }
        return MapMove.answer(pharmacy: spot, position: model.position.flatMap(point), window: window)
    }

    /// The camera as it is, moved so that what is at this point of the screen comes to the middle of the map's room.
    private func cameraCentred(at point: CGPoint, _ proxy: MapProxy) -> MapCamera? {
        guard let now = sight.camera, let centre = proxy.convert(point, from: .global) else { return nil }
        return MapCamera(centerCoordinate: centre, distance: now.distance, heading: now.heading, pitch: now.pitch)
    }

    private func turn(to position: MapCameraPosition) {
        if reduceMotion {
            camera = position
        } else {
            // As long as a sheet takes to come up, so that the two are one movement.
            withAnimation(.smooth(duration: 0.45)) { camera = position }
        }
    }

    /// The pharmacy the walking route on the map goes to, when one is drawn.
    private var routeTarget: Row? {
        guard model.position != nil else { return nil }
        return RouteLine.target(in: listing, selectedID: selectedID)
    }

    /// Every pharmacy on screen. The open ones last, so they lie on top.
    private var markers: [Row] {
        listing.all.sorted { !$0.status.isOpen && $1.status.isOpen }
    }
}

/// Drawn again only for what it shows: its actions lead to the same place whichever of them it holds.
extension PharmacyMap: Equatable {
    nonisolated static func == (a: PharmacyMap, b: PharmacyMap) -> Bool {
        a.listing == b.listing && a.now == b.now && a.selectedID == b.selectedID && a.look == b.look && a.cover == b.cover
    }
}

/// A pharmacy on the map: a disc with the status glyph. Open is the green one.
private struct MapMarker: View {
    let kind: CrossGlyph.Kind
    let selected: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let size: CGFloat = selected ? 40 : 30
        ZStack {
            Circle().fill(fill)
            Circle().strokeBorder(ring, lineWidth: kind == .open || kind == .soon ? 2 : 1.5)
            glyph(size * 0.5)
        }
        .frame(width: size, height: size)
        // A drop shadow by day. Nothing on the map glows but the route and the nearest open
        // pharmacy's halo: in the dark the open markers no longer have a glow of their own.
        .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.18), radius: 3, y: 1)
        .overlay {
            if selected { Circle().strokeBorder(Palette.action, lineWidth: 2.5).padding(-4) }
        }
        // Laid out in 44 points, which is what VoiceOver's frame shows. No touch is taken here (`MarkerPick`).
        .frame(width: 44, height: 44)
    }

    private var fill: Color {
        switch kind {
        case .open: Palette.markerOpen
        case .soon: Palette.soonFill
        default: Palette.disc
        }
    }

    private var ring: Color {
        switch kind {
        case .open, .soon: Palette.markerRing
        default: Palette.discRing
        }
    }

    @ViewBuilder
    private func glyph(_ size: CGFloat) -> some View {
        switch kind {
        case .open:
            CrossShape().fill(Palette.markerOpenInk).frame(width: size, height: size)
        case .soon:
            CrossShape().fill(Color(red: 0x3D / 255, green: 0x2A / 255, blue: 0)).frame(width: size, height: size)
        case .closed, .unknown:
            CrossGlyph(kind: kind, size: size)
        }
    }
}

/// The walking route as the map strokes it, widest first, as the web's `lib/map/style.ts` draws it.
/// Apple's map can't blur a line, so the web's blurred glow under it is drawn as faint strokes,
/// each narrower than the one before: where they lie on top of one another it is strongest, and
/// the strengths below are worked out so that at every distance from the line the glow is as
/// strong as the web's (MapLibre fades a blurred line evenly across the blur's width). It never moves.
///
/// - By day: the route's cobalt, 28 pt wide with an 18 pt blur at 0.34; over it the white casing,
///   10 pt, and the line, 5.5 pt.
/// - In the dark: sky blue, 30 pt with a 20 pt blur at 0.42, and the web's own glow under the
///   line, 14 pt with a 9 pt blur at 0.55; over them the line, 5 pt.
enum RouteStroke {
    struct Layer: Identifiable {
        var id: Int
        var color: Color
        var width: CGFloat
    }

    /// Width in points, and opacity.
    static let lightGlow: [(CGFloat, Double)] = [(28, 0.015), (25, 0.03), (22, 0.03), (19, 0.03), (16, 0.031), (13, 0.032)]
    static let darkGlow: [(CGFloat, Double)] = [(30, 0.016), (27, 0.032), (24, 0.033), (21, 0.034), (18, 0.035), (15, 0.051), (12, 0.128), (9, 0.138), (6, 0.151)]

    static func layers(dark: Bool) -> [Layer] {
        var layers = (dark ? darkGlow : lightGlow).enumerated().map { Layer(id: $0.offset, color: Palette.route.opacity($0.element.1), width: $0.element.0) }
        if !dark { layers.append(Layer(id: layers.count, color: Palette.routeCasing, width: 10)) }
        layers.append(Layer(id: layers.count, color: Palette.route, width: dark ? 5 : 5.5))
        return layers
    }
}

/// How the halo comes in, as the web's: once, when the results first appear, 1.4 s from 0.18 s
/// on, after its marker is there. From nothing at 70 % of its size it grows to 118 % and full
/// strength at 40 % of the way, then settles to its size. Each stretch on the curve
/// `cubic-bezier(0.33, 0, 0.25, 1)`, as CSS eases between keyframes.
enum HaloMotion {
    static let delay = 0.18
    static let duration = 1.4
    private static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.33, y: 0), endControlPoint: UnitPoint(x: 0.25, y: 1))

    /// The halo's scale and opacity this long after it first appeared.
    static func at(_ elapsed: Double) -> (scale: Double, opacity: Double) {
        let t = (elapsed - delay) / duration
        guard t > 0 else { return (0.7, 0) }
        guard t < 1 else { return (1, 1) }
        if t < 0.4 {
            let u = curve.value(at: t / 0.4)
            return (0.7 + 0.48 * u, u)
        }
        let u = curve.value(at: (t - 0.4) / 0.6)
        return (1.18 - 0.18 * u, 1)
    }

    static func done(_ elapsed: Double) -> Bool { elapsed >= delay + duration }
}

/// The halo around the nearest open pharmacy's marker, as the web's: a soft ring of the sign's
/// own colour, green, or amber when it closes soon (a green halo would say open where the sign
/// says soon). It lies behind its marker, takes no touch and says nothing to VoiceOver: the
/// marker over it does. It moves once, when the results first appear; with Reduce Motion it is
/// there at full strength from the start.
private struct Halo: View {
    let soon: Bool
    /// When this halo first appeared for these results. Kept by the results, so that the map
    /// drawing it again, after a pan or a new minute, doesn't play it again.
    @Binding var since: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var settled = false

    /// The marker's 44 points and 22 on every side, as the web's halo stands around its button.
    static let size: CGFloat = 88

    var body: some View {
        Group {
            if reduceMotion || settled {
                glow
            } else if let since {
                TimelineView(.animation) { context in
                    let now = HaloMotion.at(context.date.timeIntervalSince(since))
                    glow.scaleEffect(now.scale).opacity(now.opacity)
                }
                .task {
                    let left = HaloMotion.delay + HaloMotion.duration - Date.now.timeIntervalSince(since)
                    if left > 0 { try? await Task.sleep(for: .seconds(left)) }
                    settled = true
                }
            } else {
                Color.clear.onAppear { since = .now }
            }
        }
        .frame(width: Self.size, height: Self.size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            if let since, HaloMotion.done(Date.now.timeIntervalSince(since)) { settled = true }
        }
    }

    /// The web's `radial-gradient(closest-side, inner 30 %, outer 62 %, transparent)`.
    private var glow: some View {
        let dark = colorScheme == .dark
        let color = soon ? Palette.soonFill : Palette.lit
        let (inner, outer) = soon ? (dark ? (0.55, 0.22) : (0.7, 0.3)) : (dark ? (0.6, 0.24) : (0.6, 0.26))
        return Circle().fill(RadialGradient(
            gradient: Gradient(stops: [
                .init(color: color.opacity(inner), location: 0.3),
                .init(color: color.opacity(outer), location: 0.62),
                .init(color: color.opacity(0), location: 1),
            ]),
            center: .center, startRadius: 0, endRadius: Self.size / 2
        ))
    }
}

/// Where the map looks: a view that holds the given points with room around them.
enum MapFraming {
    static func position(around points: [LatLon]) -> MapCameraPosition? {
        guard let first = points.first else { return nil }
        var rect = MKMapRect.null
        for point in points {
            let origin = MKMapPoint(CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon))
            rect = rect.union(MKMapRect(origin: origin, size: MKMapSize(width: 0, height: 0)))
        }
        // Never closer than a few blocks, and a quarter of the span as room on every side.
        let least = MKMapPointsPerMeterAtLatitude(first.lat) * 500
        let side = max(rect.size.width, rect.size.height, least)
        let grown = rect.insetBy(dx: -((side - rect.size.width) / 2 + side * 0.25), dy: -((side - rect.size.height) / 2 + side * 0.25))
        return .rect(grown)
    }
}
