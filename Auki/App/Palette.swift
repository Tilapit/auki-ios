import SwiftUI
import UIKit

/// The colours of the web's `app/globals.css`, light and dark. One name per role, as there.
enum Palette {
    /// Text: the words, what stands beside them, and the quietest of the three.
    static let ink = dynamic(0x0B1B31, 0xEAF1F8)
    static let ink2 = dynamic(0x45556E, 0xA9B8CC)
    static let meta = dynamic(0x56657D, 0x8FA2BC)

    static let paper = dynamic(0xF4F8FC, 0x071427)
    /// What an outlined button and a field are filled with.
    static let surface = dynamic(0xFFFFFF, 0x0E2342)
    /// The sheet over the map. In the dark it is a step lighter than the map at night.
    static let sheet = dynamic(0xFFFFFF, 0x0F2646)
    /// An inset group inside the sheet, and the rules in it.
    static let inset = dynamic(0xF0F4F9, 0x17335C)
    static let insetRule = dynamic(0xDCE4EE, 0x26477A)
    /// A quiet button's fill, and a pressed outlined one's.
    static let quiet = dynamic(0xEEF3F8, 0x16305A)
    static let selected = dynamic(0xE3EEF6, 0x14315C)
    static let hair = dynamic(0xD5DFEA, 0x1D3A63)
    static let hair2 = dynamic(0xE3EAF2, 0x1A3356)
    static let outline = dynamic(0xC5D1DF, 0x2E4C78)
    /// A sheet's grabber: the web's `color-mix(in srgb, var(--meta) 72%, var(--sheet))`, about 3:1 against the sheet.
    static let grabber = dynamic(0x8590A1, 0x6B7F9B)
    /// The bar that floats on the map.
    static let float = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x0E2342, alpha: 0.94) : UIColor(hex: 0xFFFFFF, alpha: 0.95) })
    /// A pressed card: the web's `color-mix(in srgb, var(--ink) 7%, transparent)`.
    static let pressed = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0xEAF1F8, alpha: 0.07) : UIColor(hex: 0x0B1B31, alpha: 0.07) })

    static let action = dynamic(0x2F5CA6, 0x8BBAEC)
    static let actionPressed = dynamic(0x244C8F, 0xB7D3F2)
    static let onAction = dynamic(0xFFFFFF, 0x071427)
    /// Links, and the icons of things that can be pressed.
    static let link = action

    /// Open: the text, the glyph, and the glow the glyph has in the dark.
    static let open = dynamic(0x0D6E4F, 0x6EE7B7)
    static let openGlyph = dynamic(0x0F8F63, 0x3DDBA0)
    static let openGlow = Color(red: 61 / 255, green: 219 / 255, blue: 160 / 255, opacity: 0.8)
    /// Closes soon: the text and the outline; the fill is the same amber in both themes.
    static let soon = dynamic(0x8A5A06, 0xF2B544)
    static let soonFill = Color(hex: 0xF2B544)
    static let soonTint = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0xF2B544, alpha: 0.16) : UIColor(hex: 0xFCEFD6) })
    static let closedGlyph = dynamic(0x6B7990, 0x7487A5)
    /// Ehditkö's timeline: the way from arriving to closing, and the same when the slack is tight.
    static let track = dynamic(0x9AD5BC, 0x2A7F66)
    static let trackSoon = dynamic(0xECD29A, 0x7A5F1F)

    /// The map's markers.
    static let markerOpen = dynamic(0x0D6E4F, 0x3DDBA0)
    static let markerOpenInk = dynamic(0xFFFFFF, 0x03241A)
    static let markerRing = dynamic(0xFFFFFF, 0x071427)
    static let disc = dynamic(0xFFFFFF, 0x132C52)
    static let discRing = dynamic(0x93A1B5, 0x5A7096)

    /// The walking route on the map, as the web's `lib/map/style.ts`: cobalt on a white casing by
    /// day, sky blue in the dark. Its glow is the line's own colour, soft and wide, under it.
    static let route = dynamic(0x2F5CA6, 0x8BBAEC)
    static let routeCasing = Color.white

    /// The app's mark: the lit cross on navy, the same in both themes. The lit green is also the
    /// halo's around the nearest open pharmacy on the map.
    static let navy = Color(hex: 0x0B1B31)
    static let lit = Color(hex: 0x3DDBA0)
    static let litCore = Color(hex: 0x7FF5C9)

    /// On the dusk scenes: the small print, and quiet text.
    static let duskMuted = Color(hex: 0x9DB0CB)
    static let duskSoft = Color(hex: 0xD6E3F4)

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(UIColor(hex: hex))
    }
}

extension Color {
    /// A colour as the sky gives it (`Sky`): 0xRRGGBB, the same in both themes.
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }
}
