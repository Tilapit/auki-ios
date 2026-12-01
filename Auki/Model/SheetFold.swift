import CoreGraphics

/// Where the results' sheet rests, as the web's first view (its pull request #49): under a
/// whole section, never through one, so more of the map shows than at half the screen.
/// Pure: the sheet measures where its sections end, this gives the heights.
enum SheetFold {
    /// The sections of the sheet, from the top. Each is measured at its lower edge.
    enum Section: Hashable, Sendable {
        /// The head of the card that leads: its label, the name, how far.
        case head
        /// The whole card: status or timeline, old hours, the buttons, a second pharmacy when it names one.
        case card
        /// "Näytä apteekissa", abroad.
        case counter
        /// "Resepti kotimaasta?", abroad.
        case banner
        /// "Muut lähellä · N apteekkia", the way to the list.
        case others
    }

    /// The grabber's own height, above everything measured.
    static let grabber: CGFloat = 22
    /// Room under the last section before the sheet's edge, where the screen has no home indicator.
    static let foot: CGFloat = 8
    /// The same where it has one: the sheet reaches down behind the indicator, and the last section ends this far above the sheet's edge.
    static let footOverIndicator: CGFloat = 12
    /// The card's place takes at most this share of the screen: the rest is the map's.
    static let share: CGFloat = 0.6
    /// The same under a pharmacy's sheet, which at half the screen covers a little more than half of it.
    static let underDetails: CGFloat = 0.5
    /// Two places this close to one another would be one: the finger could not tell them apart.
    static let apart: CGFloat = 60

    /// The sheet's two lower places: `peek`, the head of the card alone, for the map; and `card`,
    /// where it starts. `card` ends under "Muut lähellä" when everything above that fits in 60 %
    /// of the screen; otherwise under the last whole section that does, and the rest is a pull
    /// up away; and at 60 % when not even the card fits.
    ///
    /// The heights are the system's: a sheet's height is counted from above the screen's lower
    /// safe area (`inset`), and its content goes on down through that.
    ///
    /// `share` is how much of the screen the card's place may take: `share` by itself, and
    /// `underDetails` while a pharmacy's sheet is up, or its card is, so that the results never
    /// stand taller than the sheet over them.
    static func heights(ends: [Section: CGFloat], screen: CGFloat, inset: CGFloat = 0, share: CGFloat = SheetFold.share) -> (peek: CGFloat, card: CGFloat) {
        let limit = (screen * share).rounded() - inset
        let under = inset > 0 ? footOverIndicator - inset : foot
        func height(_ section: Section) -> CGFloat? { ends[section].map { (grabber + $0 + under).rounded() } }
        let fitting = [Section.others, .banner, .counter, .card].compactMap(height).first { $0 <= limit }
        let card = fitting ?? (ends.isEmpty ? 300 : limit)
        // The lowest place is the head alone, and always clearly lower than the card's.
        let peek = min(height(.head) ?? 112, card - apart)
        return (max(peek, 72), card)
    }

    /// True when the sheet also stops at half the screen, between the card's place and the list.
    /// It doesn't where the card's own place is about there already, or above it: abroad with
    /// the counter row and the banner, with the largest text sizes, for a pharmacy that is picked.
    ///
    /// Half the screen is the system's own medium place, the one a pharmacy's sheet opens at, so
    /// that the two stand at the same height; `MapMove.detailsShare` is how much of the screen it covers.
    static func stopsAtHalf(card: CGFloat, screen: CGFloat, inset: CGFloat = 0) -> Bool {
        half(screen: screen, inset: inset) - card >= apart
    }

    /// The height of half the screen as `heights` counts heights.
    static func half(screen: CGFloat, inset: CGFloat = 0) -> CGFloat {
        screen * MapMove.detailsShare - inset
    }
}
