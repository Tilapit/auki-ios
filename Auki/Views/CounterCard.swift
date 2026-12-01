import SwiftUI
import UIKit

/// The card to show at the counter: the web's `components/CounterCard.tsx`. The whole screen,
/// the pharmacy's language large and English under it.
///
/// - Always light, also in dark mode: a stranger reads it at arm's length in a lit pharmacy,
///   like a paper document.
/// - It offers only the formats that make sense for the pair, and a switch between them where
///   there are more than one.
/// - While it is open the screen stays awake (`isIdleTimerDisabled`): the card is held out to
///   someone, and a screen that dims on the way to the counter has to be woken in front of
///   them. The card says so.
/// - Where no native speaker has read the lines, it says on its face that the translation is
///   unreviewed, before the lines.
struct CounterCard: View {
    let card: Guidance.Card
    var initialFormat: Guidance.Format?
    let onClose: () -> Void

    @Environment(\.texts) private var texts
    @State private var chosen: Guidance.Format?
    /// Whether the screen is being kept awake: the card says so only when it is, as the web's does.
    @State private var awake = false

    /// What the user pressed wins over what the card was opened with, and both give way to what the pair offers.
    private var format: Guidance.Format? {
        let wanted = chosen ?? initialFormat
        if let wanted, card.lines(wanted) != nil { return wanted }
        return card.formats.first
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !card.reviewed {
                        Label(texts.counterUnreviewed, systemImage: "exclamationmark.triangle")
                            .type(.m, 650)
                            .foregroundStyle(Palette.soon)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Palette.soonTint, in: Capsule())
                            .accessibilityIdentifier("counter-unreviewed")
                    }

                    if card.formats.count > 1 {
                        Picker(texts.counterFormat, selection: Binding(get: { format ?? .paper }, set: { chosen = $0 })) {
                            ForEach(card.formats, id: \.self) { Text(texts.counterFormatName($0)).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("counter-format")
                    }

                    if let format, let lines = card.lines(format) {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(lines.local.enumerated()), id: \.offset) { index, line in
                                // Large enough for a stranger to read at arm's length.
                                Text(spoken(line, card.lang))
                                    .type(index < 2 ? .counter : .counterMore, index < 2 ? 650 : 600, line: index < 2 ? 1.27 : 1.32)
                                    .foregroundStyle(Palette.ink)
                            }
                        }
                        .accessibilityIdentifier("counter-local")

                        // Where the pharmacy's language is English, the lines above are the English.
                        if !card.isEnglish {
                            Text(spoken(lines.english, "en"))
                                .type(.b, line: 1.45)
                                .foregroundStyle(Palette.ink2)
                                .padding(.top, 14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(alignment: .top) { Rectangle().fill(Palette.hair2).frame(height: 1) }
                                .accessibilityIdentifier("counter-english")
                        }

                        help(format)
                    }

                    if awake {
                        Text(texts.counterAwake)
                            .type(.s)
                            .foregroundStyle(Palette.meta)
                            .accessibilityIdentifier("counter-awake")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color.white.ignoresSafeArea())
        // The card is light in both themes: its colours, and the status bar over it.
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.light)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            awake = UIApplication.shared.isIdleTimerDisabled
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            awake = false
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("counter-card")
    }

    private var bar: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(texts.counterTitle)
                .type(.b, 650)
                .foregroundStyle(Palette.ink2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            RoundButton(icon: .close, label: texts.close, action: onClose)
                .accessibilityIdentifier("counter-close")
        }
        .padding(EdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 12))
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.hair2).frame(height: 1) }
    }

    /// What to ask for when the first answer is no: the pharmacist, in both languages.
    private func help(_ format: Guidance.Format) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(format == .ePrescription ? texts.counterIfNotFound : texts.counterIfRefused)
                .type(.s, line: 1.5)
                .foregroundStyle(Palette.meta)
            Text(spoken(card.pharmacist.local, card.lang))
                .type(.counterHelp, 650, line: 1.3)
                .foregroundStyle(Palette.ink)
            if !card.isEnglish {
                Text(spoken(card.pharmacist.english, "en"))
                    .type(.m, line: 1.5)
                    .foregroundStyle(Palette.ink2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Palette.hair, lineWidth: 1))
    }

    /// A line VoiceOver reads in its own language.
    private func spoken(_ line: String, _ language: String) -> AttributedString {
        var text = AttributedString(line)
        text.languageIdentifier = language
        return text
    }
}
