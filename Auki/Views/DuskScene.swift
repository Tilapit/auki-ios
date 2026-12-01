import SwiftUI

/// The sky scene of the first window and the place search, as the web's
/// `components/DuskScene.tsx`: a sky that follows the sun (`Sky`), the skyline with its one lit
/// cross, and the street under it, where the actions and the small print are. The same in both themes.
struct DuskScene<Left: View, Content: View, Actions: View>: View {
    /// The place search has a lower skyline: the field and its note need the room.
    var low = false
    /// Top left: the wordmark, or the way back.
    @ViewBuilder let left: Left
    @ViewBuilder let content: Content
    /// In the dark band that continues the street.
    @ViewBuilder let actions: Actions

    @Environment(\.texts) private var texts
    @Environment(\.scenePhase) private var scenePhase
    @State private var sky = Sky(at: Double(AppClock.now()), zone: TimeZone.current.identifier)

    var body: some View {
        GeometryReader { geometry in
            let top = geometry.safeAreaInsets.top
            ScrollView {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        left
                            .frame(minHeight: 44)
                            .padding(.top, 12)
                        content
                            .padding(.top, low ? 24 : 56)
                            .frame(maxWidth: 560, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, top)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Skyline(sky: sky)
                        .frame(maxWidth: .infinity, minHeight: low ? 150 : 200, idealHeight: low ? 230 : 320, maxHeight: low ? 230 : 320)
                    actions
                        .frame(maxWidth: .infinity)
                        .background(Palette.navy)
                    Text(texts.projectLines)
                        .type(.xs, line: 1.5)
                        .foregroundStyle(Palette.duskMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(EdgeInsets(top: 6, leading: 16, bottom: 14 + geometry.safeAreaInsets.bottom, trailing: 16))
                        .frame(maxWidth: .infinity)
                        .background(Palette.navy)
                }
                .frame(minHeight: geometry.size.height + top + geometry.safeAreaInsets.bottom)
                .background(alignment: .top) { gradient }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .clearEdges()
            .ignoresSafeArea(.container)
            // Above the sky there is no more sky: pulled past its ends the page is the street's colour.
            .background(Palette.navy.ignoresSafeArea())
        }
        // The keyboard comes up over the street: the field is at the top, and nothing moves for it.
        .ignoresSafeArea(.keyboard)
        .foregroundStyle(.white)
        .tint(.white)
        .background(DarkWindow())
        // Back from the background: the sun has moved.
        .onChange(of: scenePhase) { if scenePhase == .active { sky = Sky(at: Double(AppClock.now()), zone: TimeZone.current.identifier) } }
    }

    private var gradient: some View {
        LinearGradient(
            stops: zip(sky.stops, [0, 0.3, 0.5, 0.66, 0.76, 0.84]).map { Gradient.Stop(color: Color(rgb: $0), location: $1) },
            startPoint: .top, endPoint: .bottom
        )
    }
}

/// The status bar over the sky is white in both themes: while a dusk scene is in the window, the
/// window is dark. (A preferred colour scheme would do it too, and stay: the results' sheet came up
/// dark over a light map.)
private struct DarkWindow: UIViewRepresentable {
    final class Marker: UIView {
        /// How many scenes are in a window: one may come before the other has gone.
        private static var shown = 0

        override func willMove(toWindow new: UIWindow?) {
            super.willMove(toWindow: new)
            guard let window, new == nil else { return }
            Self.shown -= 1
            if Self.shown == 0 { window.overrideUserInterfaceStyle = .unspecified }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window else { return }
            Self.shown += 1
            window.overrideUserInterfaceStyle = .dark
        }
    }

    func makeUIView(context: Context) -> Marker {
        let marker = Marker()
        marker.isUserInteractionEnabled = false
        return marker
    }

    func updateUIView(_ view: Marker, context: Context) {}
}

private extension View {
    /// The system shades a scrolled page's edges under the status bar. The sky has its own colour there.
    @ViewBuilder
    func clearEdges() -> some View {
        if #available(iOS 26.0, *) {
            scrollEdgeEffectHidden(true, for: .all)
        } else {
            self
        }
    }
}

/// The app's mark and its name, at the top of the first window.
struct Wordmark: View {
    var body: some View {
        HStack(spacing: 10) {
            AppMark(size: 30)
            Text(Brand.name)
                .type(.l, 750, tracking: -0.01)
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
    }
}

/// On the dusk scene: the one white button.
struct DuskButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.large, 700, line: 1.2)
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.navy)
            .padding(.horizontal, 28)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(configuration.isPressed ? Color(rgb: 0xE3EEF6) : .white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// And its quiet companion.
struct DuskTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .type(.b, 650, line: 1.2)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.7 : 1))
            .padding(.horizontal, 8)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// On the dusk scene, a button with a navy face: the search's own.
struct DuskSubmitStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        configuration.label
            .type(.body, 700, line: 1.2)
            .foregroundStyle(.white.opacity(isEnabled ? 1 : 0.6))
            .padding(.horizontal, 20)
            .frame(minHeight: 56)
            .background(Palette.navy.opacity(configuration.isPressed ? 0.8 : 1), in: shape)
            .overlay(shape.strokeBorder(Palette.duskSoft.opacity(0.45), lineWidth: 1.5))
    }
}

/// What a search came to, or why the position didn't come: dark enough to keep white text at
/// 4.5:1 over the palest daytime horizon.
struct DuskNote<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(rgb: 0x071427).opacity(0.62), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// The status line in the place of the first window's button, so that nothing jumps when the state changes.
struct DuskStatus: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        HStack(spacing: 12) {
            CrossShape()
                .fill(Palette.lit)
                .frame(width: 20, height: 20)
                .shadow(color: Palette.lit.opacity(0.9), radius: 5)
                .opacity(dim ? 0.35 : 1)
                .accessibilityHidden(true)
            Text(text)
                .type(.body, 650, line: 1.25)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 56)
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Palette.duskSoft.opacity(0.45), lineWidth: 1.5))
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { dim = true }
        }
    }
}
