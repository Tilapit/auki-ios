import CoreGraphics

/// Where the sheet over the map rests, as the web's first view (its pull request #49): under a
/// whole section, never through one, so more of the map shows than at half the screen.
/// Pure: the sheet measures where its sections end, this gives the heights.
enum SheetFold {
    /// The sections of the sheet, from the top. Each is measured at its lower edge.
    enum Section: Hashable, Sendable {
        /// The head of the card that leads: its label, the name, how far, and its status when that is one line.
        case head
        /// The card with its main actions.
        case card
        /// Its rows: "Ei varastossa? Seuraava auki", "Näytä apteekissa".
        case rows
        /// A second pharmacy the card names: the next one open, the one that opens first.
        case second
        /// What must be seen first, and so is never under the way to the list: the next one open
        /// when the walk ends too late, the duty lookup, 112 where nothing is open.
        case keep
        /// Everything above the list: abroad the prescription's section too.
        case lead
        /// "Muut lähellä · N apteekkia", the way to the list, in its own place over the list.
        case others
        /// A pharmacy's details: down to the row of main actions.
        case actions
        /// And down to the hours and the contacts.
        case facts
    }

    /// The grabber's own height, above everything measured.
    static let grabber: CGFloat = 26
    /// Room under the last section before the sheet's edge, where the screen has no home indicator.
    static let foot: CGFloat = 8
    /// The same where it has one: the sheet reaches down behind the indicator, and the last section ends this far above the sheet's edge.
    static let footOverIndicator: CGFloat = 12
    /// Under a pharmacy's details, whose last section is not a row of the list.
    static let footOfDetails: CGFloat = 16
    /// The card's place takes at most this share of the screen: the rest is the map's.
    static let share: CGFloat = 0.6
    /// Two places this close to one another would be one: the finger could not tell them apart.
    static let apart: CGFloat = 60

    struct Places: Equatable {
        /// The head of the card alone, for the map.
        var peek: CGFloat
        /// Where the sheet starts.
        var card: CGFloat
        /// Where the way to the list lies while the sheet stands at its card, from the top of what
        /// the sheet holds: right under the last whole section that fits, over the later ones. Nil
        /// where that is its own place over the list, or where there is no room for it.
        var lifted: CGFloat?
        /// The last section in view over it then: what comes after is covered.
        var last: Section?

        /// True where the way to the list lies over this section.
        func covers(_ section: Section) -> Bool {
            let order: [Section] = [.card, .rows, .second, .lead]
            guard lifted != nil, let last, let end = order.firstIndex(of: last), let at = order.firstIndex(of: section) else { return false }
            return at > end
        }
    }

    /// The sheet's two lower places. `card` ends under the way to the list, which is always in
    /// view there, and that lies under the last whole section that leaves half the screen a place
    /// of its own: what comes after, as abroad the prescription's section, is a pull up away. Where
    /// no section does, under the last that fits in 60 % of the screen; and when not even the card
    /// fits, at 60 %.
    ///
    /// The heights are the system's: a sheet's height is counted from above the screen's lower
    /// safe area (`inset`), and its content goes on down through that.
    static func heights(ends: [Section: CGFloat], screen: CGFloat, inset: CGFloat = 0) -> Places {
        let limit = (screen * share).rounded() - inset
        let underHalf = half(screen: screen, inset: inset) - apart
        let under = inset > 0 ? footOverIndicator - inset : foot
        func height(_ content: CGFloat) -> CGFloat { (grabber + content + under).rounded() }

        var card = ends.isEmpty ? 300 : limit
        var lifted: CGFloat?
        // The way to the list with the room over it.
        let others = ends[.others].flatMap { end in ends[.lead].map { end - $0 } } ?? 0
        let keep = ends[.keep] ?? 0
        let folds = [Section.lead, .second, .rows, .card].compactMap { section in ends[section].map { (section: section, end: $0) } }.filter { $0.end >= keep }
        var last: Section?
        if let fold = folds.first(where: { height($0.end + others) <= underHalf }) ?? folds.first(where: { height($0.end + others) <= limit }) {
            card = height(fold.end + others)
            if others > 0, fold.end != ends[.lead] {
                lifted = fold.end
                last = fold.section
            }
        } else if let alone = folds.last, height(alone.end) <= limit {
            card = height(alone.end)
        }
        // The lowest place is the head alone, and always clearly lower than the card's.
        let peek = min(ends[.head].map(height) ?? 112, card - apart)
        return Places(peek: max(peek, 72), card: card, lifted: lifted, last: last)
    }

    /// Where a pharmacy's details rest with the map above them: under its hours and contacts when
    /// they fit in 60 % of the screen, else under the row of main actions.
    static func details(ends: [Section: CGFloat], screen: CGFloat, inset: CGFloat = 0) -> CGFloat {
        let limit = (screen * share).rounded() - inset
        let under = inset > 0 ? footOfDetails - inset : footOfDetails
        let folds = [Section.facts, .actions].compactMap { ends[$0] }.map { (grabber + $0 + under).rounded() }
        return folds.first { $0 <= limit } ?? limit
    }

    /// True when the sheet also stops at half the screen, between the card's place and the list.
    /// It doesn't where the card's own place is about there already, or above it: with the largest
    /// text sizes, and where the card names a second pharmacy that has to be seen first.
    static func stopsAtHalf(card: CGFloat, screen: CGFloat, inset: CGFloat = 0) -> Bool {
        half(screen: screen, inset: inset) - card >= apart
    }

    /// The height of half the screen as `heights` counts heights. It is the system's own medium
    /// place, a little more than half; `MapMove.halfShare` is how much of the screen it covers.
    static func half(screen: CGFloat, inset: CGFloat = 0) -> CGFloat {
        screen * MapMove.halfShare - inset
    }
}
