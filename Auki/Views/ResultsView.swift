import MapKit
import SwiftUI

/// The results: the map, a bar over it that says where and when, and over the map's lower part
/// a sheet with the nearest open pharmacy's card and, after it, the others. The sheet has three
/// places, as on the web: the card's head alone, the card with "Muut lähellä" under it, the list.
struct ResultsView: View {
    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Where the results' sheet rests.
    enum Rest: Equatable {
        /// The head of the card: the most map.
        case peek
        /// The card, with the way to the others under it. Where the results start.
        case card
        /// Fully up: the list.
        case list
    }

    @State private var now = AppClock.now()
    @State private var camera: MapCameraPosition = .automatic
    @State private var rest: Rest = ResultsView.startRest
    /// Where the sheet's sections end, as it last measured them (`SheetFold`).
    @State private var ends: [SheetFold.Section: CGFloat] = [:]
    @State private var sheetShown = true
    /// True while the picked pharmacy's own sheet is up. Swiped down, the pharmacy stays picked.
    @State private var detailsShown = false
    /// Where the pharmacy's own sheet rests: half the screen, or all of it.
    @State private var detailDetent: PresentationDetent = ResultsView.startDetailDetent
    /// Set by a press on a card: the pharmacy's sheet then opens fully up.
    @State private var opensInFull = false
    /// The pharmacy the sheet was last opened for: it outlives the selection by the moment the sheet takes to slide away.
    @State private var lastPickedID: String?
    /// A pharmacy picked on the map: the list scrolls to its row. One picked in the list is already in view.
    @State private var pickedOnMap: String?
    #if DEBUG
    /// The first pick of a launch with `-details closed` leaves its sheet down.
    @State private var debugPick = true
    #endif

    var body: some View {
        let listing = model.listing(at: now)
        let picked = listing.all.first { $0.id == model.selectedID }
        // On its way down the sheet still shows the pharmacy it was opened for.
        let shown = picked ?? listing.all.first { $0.id == lastPickedID }
        GeometryReader { geometry in
            let heights = SheetFold.heights(ends: ends, screen: geometry.size.height + geometry.safeAreaInsets.top + geometry.safeAreaInsets.bottom, inset: geometry.safeAreaInsets.bottom)
            PharmacyMap(listing: listing, now: now, camera: $camera) { row in
                select(row)
                pickedOnMap = row.id
            }
                // What a sheet covers is not map to look at: framing and the map's own buttons stay above it.
                // A pharmacy's sheet opens at half the screen, whatever place the results are at under it.
                .safeAreaPadding(.bottom, detailsShown && picked != nil ? geometry.size.height * 0.5 : (rest == .peek ? heights.peek : heights.card))
                // Where the results are from, how many are open, and the ways to another place and to new results.
                .safeAreaInset(edge: .top, spacing: 0) {
                    ResultsBar(listing: listing)
                        .padding(.horizontal, 12)
                        .padding(.top, 4)
                        .padding(.bottom, 6)
                }
                .sheet(isPresented: $sheetShown) {
                    ResultsSheet(
                        listing: listing, now: now, expanded: rest == .list, scrollTarget: $pickedOnMap,
                        onSelect: select,
                        onOpen: open,
                        onNearest: backToNearest,
                        onExpand: { rest = .list },
                        onGrabber: { rest = rest == .peek ? .card : rest == .card ? .list : .card },
                        onMeasure: { if $0 != ends { ends = $0 } }
                    )
                        .presentationDetents([.height(heights.peek), .height(heights.card), .large], selection: detent(heights))
                        .presentationBackgroundInteraction(.enabled(upThrough: .height(heights.card)))
                        // The app draws the grabber itself, so that it is seen in both themes (`SheetGrabber`).
                        .presentationDragIndicator(.hidden)
                        .presentationBackground(Palette.sheet)
                        .interactiveDismissDisabled()
                        // The picked pharmacy's sheet lies over the results, as a place card does in Apple's
                        // Maps. Half the screen first, so the map and the picked marker show above it; a pull
                        // down closes it and the results are there again; and the system scrolls its content
                        // only once it is fully up. Up to half the screen the map behind it can still be used.
                        // Closed, the pharmacy stays picked: its marker, its route, and the results' card.
                        .sheet(isPresented: Binding(get: { detailsShown && picked != nil }, set: { if !$0 { detailsShown = false } })) {
                            if let shown {
                                PharmacySheet(row: shown, now: now, onShowOnMap: { showOnMap(shown) }, onClose: { detailsShown = false }, onGrabber: { detailDetent = detailDetent == .large ? .medium : .large })
                                    .presentationDetents([.medium, .large], selection: $detailDetent)
                                    // A finger on the content moves the sheet first: the content scrolls only once the sheet is fully up.
                                    .presentationContentInteraction(.resizes)
                                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                                    .presentationDragIndicator(.hidden)
                                    .presentationBackground(Palette.sheet)
                            }
                        }
                }
        }
        .ignoresSafeArea(.keyboard)
        .onAppear { frame(listing) }
        .onChange(of: model.searchedAt) { frame(model.listing(at: now)) }
        .onChange(of: model.selectedID) { _, new in
            if let new {
                lastPickedID = new
                showDetails()
            } else {
                detailsShown = false
            }
            show(new)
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

    /// The sheet's place as the system's detent, and back: the heights are measured, and change
    /// with the card (a timeline that appears, a larger text size), while the place stays.
    private func detent(_ heights: (peek: CGFloat, card: CGFloat)) -> Binding<PresentationDetent> {
        Binding(
            get: {
                switch rest {
                case .peek: .height(heights.peek)
                case .card: .height(heights.card)
                case .list: .large
                }
            },
            set: { rest = $0 == .large ? .list : $0 == .height(heights.peek) ? .peek : .card }
        )
    }

    /// A pharmacy picked from a row, the map or the card's "Reitti": its sheet opens at half the
    /// screen, and the map shows it above the sheet. The results step down from the list, so
    /// they don't stand taller than the sheet over them.
    private func select(_ row: Row) {
        if rest == .list { rest = .card }
        if model.selectedID == row.id {
            // Picked already, with its sheet swiped down: the sheet again.
            showDetails()
            show(row.id)
        } else {
            model.selectedID = row.id
        }
    }

    /// A press on a card: its pharmacy's details fully up. The card has the route and the call
    /// already: what it lacks is everything else.
    private func open(_ row: Row) {
        if detailsShown, model.selectedID == row.id {
            detailDetent = .large
        } else {
            opensInFull = true
            select(row)
        }
    }

    /// The picked pharmacy's sheet comes up: at half the screen, or fully up from a press on a
    /// card. One that is already up stays where it is.
    private func showDetails() {
        #if DEBUG
        // `-details closed`: the pick of `-select` is shown as it is with its sheet swiped down.
        if DebugOptions.value("details") == "closed", debugPick {
            debugPick = false
            return
        }
        #endif
        if !detailsShown { detailDetent = opensInFull ? .large : Self.startDetailDetent }
        opensInFull = false
        detailsShown = true
    }

    /// "Palaa lähimpään auki olevaan": nothing is picked any more, and the map shows the position
    /// and the nearest one again, with its route.
    private func backToNearest() {
        model.selectedID = nil
        detailsShown = false
        rest = .card
        frame(model.listing(at: now))
    }

    /// "Näytä kartalla" in a pharmacy's sheet: the sheet comes down to half the screen, and the map
    /// moves back to the pharmacy if it has been moved away.
    private func showOnMap(_ row: Row) {
        detailDetent = .medium
        show(row.id)
    }

    /// The map moves to hold the picked pharmacy and the position.
    private func show(_ id: String?) {
        guard let id, let picked = model.listing(at: now).all.first(where: { $0.id == id }) else { return }
        move(to: [model.position, picked.pharmacy.position].compactMap { $0 })
    }

    /// The first view of new results: the position and the pharmacy that leads.
    private func frame(_ listing: Listing) {
        let target = listing.lead ?? listing.firstToOpen ?? listing.rows.first
        move(to: [model.position, target?.pharmacy.position].compactMap { $0 })
    }

    private func move(to points: [LatLon]) {
        guard let position = MapFraming.position(around: points) else { return }
        if reduceMotion {
            camera = position
        } else {
            withAnimation(.easeInOut(duration: 0.35)) { camera = position }
        }
    }

    private static var startRest: Rest {
        #if DEBUG
        switch DebugOptions.value("detent") {
        case "peek": return .peek
        case "large", "list": return .list
        default: break
        }
        #endif
        return .card
    }

    private static var startDetailDetent: PresentationDetent {
        #if DEBUG
        if DebugOptions.value("detail") == "large" { return .large }
        #endif
        return .medium
    }
}

/// The bar over the map, as the web's: the place the results are from, with the way to another
/// place; how many are open and at what time that was true; and "Päivitä".
private struct ResultsBar: View {
    let listing: Listing

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts

    /// A searched place's name; else the town the nearest pharmacies agree on; else "Lähelläsi".
    private var place: String { model.place?.name ?? listing.town ?? texts.nearYou }

    var body: some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 1) {
                Button {
                    model.openPlaceSearch()
                } label: {
                    HStack(spacing: 6) {
                        Text(place)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                        Image(systemName: "magnifyingglass")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.action)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(texts.searchElsewhere)
                .accessibilityValue(place)
                .accessibilityIdentifier("search-elsewhere")
                .disabled(model.isRefreshing)
                if let searchedAt = model.searchedAt {
                    Text(listing.isStale ? texts.updated(searchedAt) : texts.openAt(listing.openCount, searchedAt))
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Palette.meta)
                        .lineLimit(1)
                        .accessibilityIdentifier("results-title")
                }
            }
            .padding(.leading, 16)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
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
                        Image(systemName: "arrow.clockwise").font(.body.weight(.semibold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(model.place == nil ? texts.refresh : texts.refreshPlace)
            .accessibilityIdentifier("refresh")
            .disabled(model.isRefreshing)
        }
        .background(Palette.sheet, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Palette.hair, lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        .tint(Palette.action)
    }
}

/// The map: Apple's, with the pharmacies as the app's own markers and the device's position as the system draws it.
private struct PharmacyMap: View {
    let listing: Listing
    let now: Int
    @Binding var camera: MapCameraPosition
    let onSelect: (Row) -> Void
    /// When the nearest open pharmacy's halo first appeared on these results (`Halo`).
    @State private var haloSince: Date?

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let haloed = RouteLine.halo(in: listing)
        MapReader { proxy in
            Map(position: $camera) {
                // The walking route, under every marker: its glow first, then the line.
                if let position = model.position, let target = RouteLine.target(in: listing, selectedID: model.selectedID), let path = target.walk?.path {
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
                        MapMarker(kind: row.glyph, selected: row.id == model.selectedID)
                            // To VoiceOver and Switch Control it is a button of its own, which picks the pharmacy.
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(row.pharmacy.name ?? texts.fallbackName), \(texts.status(row.status, zone: row.pharmacy.zone, now: now)), \(texts.travel(row).spoken)")
                            .accessibilityAddTraits(row.id == model.selectedID ? [.isButton, .isSelected] : .isButton)
                            .accessibilityIdentifier(row.id == model.selectedID ? "marker-picked" : "marker")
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
                    .annotationTitles(row.id == model.selectedID ? .automatic : .hidden)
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
                        MarkerPick.Marker(id: row.id, centre: $0, selected: row.id == model.selectedID)
                    }
                }
                if let id = MarkerPick.marker(at: point, among: shown), let row = markers.first(where: { $0.id == id }) { onSelect(row) }
            }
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

    /// The pharmacy the walking route on the map goes to, when one is drawn.
    private var routeTarget: Row? {
        guard model.position != nil else { return nil }
        return RouteLine.target(in: listing, selectedID: model.selectedID)
    }

    /// Every pharmacy on screen. The open ones last, so they lie on top.
    private var markers: [Row] {
        listing.all.sorted { !$0.status.isOpen && $1.status.isOpen }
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
