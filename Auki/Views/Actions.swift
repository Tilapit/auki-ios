import SwiftUI

/// The web's icons (`components/Icon.tsx`), path for path: one rounded stroke, in the colour they stand in.
enum WebIcon: String {
    case walk, directions, phone, search, refresh, chevron, back, close, card, document, clock, plus, minus, external
}

struct Icon: View {
    let icon: WebIcon
    @ScaledMetric private var size: CGFloat

    init(_ icon: WebIcon, size: CGFloat = 20) {
        self.icon = icon
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        Image("icon-\(icon.rawValue)")
            .renderingMode(.template)
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// How the card and a pharmacy's details offer what can be done, as the web's `components/Actions.tsx`:
//
// - the main actions as one row of equal buttons, the icon over the word: route, call, medicine;
// - everything else as rows of a list in an inset group, each with an icon in front and a mark
//   at its end that says what a press does: a chevron for what opens here, the mark of a link
//   for what leaves the app.

/// The row of main actions. Its buttons share the width equally, however many there are; with
/// the largest text sizes they stand one under the other.
struct ActionBar<Content: View>: View {
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        layout { content }
            // As tall as the tallest of them, all of them.
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct ActionButton: View {
    let icon: WebIcon
    /// One or two words.
    let title: String
    /// A second, small line: where the button leads, when its word doesn't say (the map app's name).
    var sub: String?
    var primary = false
    /// It leaves the app: its corner carries the mark of a link.
    var external = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Icon(icon, size: 22)
                    .foregroundStyle(primary ? Palette.onAction : Palette.link)
                Text(title)
                    .type(.m, 650, line: 1.2)
                    .multilineTextAlignment(.center)
                if let sub {
                    Text(sub)
                        .type(.sub, line: 1.2)
                        .multilineTextAlignment(.center)
                        .opacity(0.85)
                        .padding(.top, -3)
                }
            }
            .foregroundStyle(primary ? Palette.onAction : Palette.ink)
            .padding(EdgeInsets(top: 11, leading: 6, bottom: 9, trailing: 6))
            .frame(maxWidth: .infinity, minHeight: 66, maxHeight: .infinity, alignment: .top)
            .overlay(alignment: .topTrailing) {
                if external {
                    Icon(.external, size: 14)
                        .foregroundStyle(primary ? Palette.onAction : Palette.ink)
                        .opacity(0.75)
                        .padding(8)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: WebRadius.button, style: .continuous))
        }
        .buttonStyle(ActionButtonStyle(primary: primary))
    }
}

struct ActionButtonStyle: ButtonStyle {
    let primary: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: WebRadius.button, style: .continuous)
        configuration.label
            .background(primary ? (configuration.isPressed ? Palette.actionPressed : Palette.action) : (configuration.isPressed ? Palette.quiet : Palette.surface), in: shape)
            .overlay { if !primary { shape.strokeBorder(Palette.outline, lineWidth: 1.5) } }
    }
}

/// One row of a group. The whole row is its one control.
struct GroupRow: Identifiable {
    enum Front {
        case icon(WebIcon)
        /// A pharmacy's own cross.
        case cross(CrossGlyph.Kind)
    }

    /// What the touch tests find it by.
    let id: String
    let front: Front
    let title: String
    /// A second, quieter line.
    var sub: String?
    /// What a press does: opens something here, or leaves the app.
    var leaves = false
    let action: () -> Void
}

/// An inset group: a list of rows on a surface of its own.
struct RowGroup: View {
    let rows: [GroupRow]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                Button(action: row.action) { face(row) }
                    .buttonStyle(PressedRowStyle(corner: WebRadius.group))
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier(row.id)
                    // The rule between two rows starts where the text does, as in a settings list.
                    .overlay(alignment: .top) {
                        if index > 0 { Rectangle().fill(Palette.insetRule).frame(height: 1).padding(.leading, 50) }
                    }
            }
        }
        .background(Palette.inset, in: RoundedRectangle(cornerRadius: WebRadius.group, style: .continuous))
    }

    private func face(_ row: GroupRow) -> some View {
        HStack(spacing: 12) {
            Group {
                switch row.front {
                case .icon(let icon): Icon(icon, size: 22).foregroundStyle(Palette.link)
                case .cross(let kind): CrossGlyph(kind: kind, size: 20)
                }
            }
            .frame(minWidth: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(row.title)
                    .type(.b, 650, line: 1.3)
                    .foregroundStyle(Palette.ink)
                if let sub = row.sub, !sub.isEmpty {
                    Text(sub)
                        .type(.s, line: 1.4)
                        .foregroundStyle(Palette.ink2)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Icon(row.leaves ? .external : .chevron, size: row.leaves ? 16 : 18)
                .foregroundStyle(Palette.meta)
        }
        .padding(EdgeInsets(top: 9, leading: 14, bottom: 9, trailing: 12))
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }
}

/// A row or a card that darkens a little under a finger, as the web's do.
struct PressedRowStyle: ButtonStyle {
    var corner: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Palette.pressed.opacity(configuration.isPressed ? 1 : 0), in: RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

/// The web's outlined button of one line (`components/Button.tsx`): an icon and a word.
struct LineButton: View {
    let icon: WebIcon
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Icon(icon)
                Text(title).type(.b, 650, line: 1.2)
            }
            .foregroundStyle(Palette.ink)
            .padding(.leading, 13)
            .padding(.trailing, 16)
            .frame(minHeight: 44)
        }
        .buttonStyle(ActionButtonStyle(primary: false))
    }
}

/// A round button with an icon alone, 44 points across.
struct RoundButton: View {
    let icon: WebIcon
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Icon(icon)
                // The mark stops growing where it would outgrow its disc.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(Palette.ink)
                .frame(width: 44, height: 44)
                .background(Palette.quiet, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
