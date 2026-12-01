import SwiftUI
import UIKit

/// The web's type scale (`app/globals.css`): the system's own typeface in the web's sizes and
/// weights. A CSS pixel is a point, and at the usual text size these are the web's numbers; from
/// there they grow with the text size as the system's own styles do.
enum WebType: Sendable {
    /// 13.6, 14, 15, 16, 17, 21, 26.5 and 33.
    case xs, s, m, b, body, l, xl, xxl
    /// 18: the first window's button (`.lg`).
    case large
    /// 42 and 36: the first window's headline, and the search's.
    case headline, title
    /// 29 and 22, the counter card's lines, and 20, what to ask for when the answer is no.
    case counter, counterMore, counterHelp
    /// 12.5: the second line of a main action, where it leads (`.actionSub`).
    case sub
    /// 13: the bar's second line (`.barUpdated`).
    case bar

    var size: CGFloat {
        switch self {
        case .sub: 12.5
        case .bar: 13
        case .xs: 13.6
        case .s: 14
        case .m: 15
        case .b: 16
        case .body: 17
        case .large: 18
        case .counterHelp: 20
        case .l: 21
        case .counterMore: 22
        case .xl: 26.5
        case .counter: 29
        case .xxl: 33
        case .title: 36
        case .headline: 42
        }
    }

    /// The system style it grows with.
    var style: Font.TextStyle {
        switch self {
        case .sub, .bar, .xs, .s: .footnote
        case .m: .subheadline
        case .b: .callout
        case .body, .large: .body
        case .l, .counterHelp: .title3
        case .xl, .counterMore: .title2
        case .xxl, .counter: .title
        case .title, .headline: .largeTitle
        }
    }
}

/// The web's radii.
enum WebRadius {
    static let button: CGFloat = 12
    static let chip: CGFloat = 10
    static let group: CGFloat = 14
    static let card: CGFloat = 20
}

@MainActor
enum WebFont {
    private struct Key: Hashable {
        var size: CGFloat
        var weight: Int
        var digits: Bool
    }

    private static var made: [Key: Font] = [:]

    /// The system font at a CSS weight: 650 and 750 too, which lie between the weights that have
    /// names. (A weight asked for by its number snaps to the nearest named one; the typeface's
    /// own axis, which is what Safari sets, does not.)
    static func font(_ size: CGFloat, _ weight: Int, digits: Bool = false) -> Font {
        let key = Key(size: size, weight: weight, digits: digits)
        if let font = made[key] { return font }
        let base = UIFont.systemFont(ofSize: size)
        let wght: NSNumber = 2_003_265_652
        let variation = UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let face = weight == 400 ? base : UIFont(descriptor: base.fontDescriptor.addingAttributes([variation: [wght: weight]]), size: size)
        let font = digits ? Font(face).monospacedDigit() : Font(face)
        made[key] = font
        return font
    }
}

private struct WebTypeStyle: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Int
    private let line: CGFloat?
    private let digits: Bool
    private let tracking: CGFloat

    /// The system typeface's own line, in its size.
    private static let ownLine: CGFloat = 1.193

    init(_ type: WebType, _ weight: Int, line: CGFloat?, digits: Bool, tracking: CGFloat) {
        _size = ScaledMetric(wrappedValue: type.size, relativeTo: type.style)
        self.weight = weight
        self.line = line
        self.digits = digits
        self.tracking = tracking
    }

    func body(content: Content) -> some View {
        // CSS gives a line its height half above and half below the letters: between two lines the two halves meet.
        let extra = line.map { ($0 - Self.ownLine) * size } ?? 0
        content
            .font(WebFont.font(size, weight, digits: digits))
            .tracking(tracking * size)
            .lineSpacing(max(0, extra))
            .padding(.vertical, extra / 2)
    }
}

extension View {
    /// Text as the web's stylesheet sets it: a size of the scale, a weight, the line's height and the letter spacing in ems, and digits of one width.
    func type(_ type: WebType, _ weight: Int = 400, line: CGFloat? = nil, digits: Bool = false, tracking: CGFloat = 0) -> some View {
        modifier(WebTypeStyle(type, weight, line: line, digits: digits, tracking: tracking))
    }
}
