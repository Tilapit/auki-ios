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
                VStack(alignment: .leading, spacing: 22) {
                    if !card.reviewed {
                        Label(texts.counterUnreviewed, systemImage: "exclamationmark.triangle")
                            .font(.subheadline.weight(.semibold))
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
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(Array(lines.local.enumerated()), id: \.offset) { index, line in
                                Text(spoken(line, card.lang))
                                    .font(index < 2 ? .title.weight(.semibold) : .title2)
                                    .foregroundStyle(Palette.ink)
                            }
                        }
                        .accessibilityIdentifier("counter-local")

                        // Where the pharmacy's language is English, the lines above are the English.
                        if !card.isEnglish {
                            Text(spoken(lines.english, "en"))
                                .font(.title3)
                                .foregroundStyle(Palette.meta)
                                .accessibilityIdentifier("counter-english")
                        }

                        help(format)
                    }

                    if awake {
                        Text(texts.counterAwake)
                            .font(.footnote)
                            .foregroundStyle(Palette.meta)
                            .accessibilityIdentifier("counter-awake")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
                .padding(.top, 8)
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
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
                    .overlay(Circle().strokeBorder(Palette.outline, lineWidth: 1.5))
            }
            .accessibilityLabel(texts.close)
            .accessibilityIdentifier("counter-close")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
    }

    /// What to ask for when the first answer is no: the pharmacist, in both languages.
    private func help(_ format: Guidance.Format) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(format == .ePrescription ? texts.counterIfNotFound : texts.counterIfRefused)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.meta)
            Text(spoken(card.pharmacist.local, card.lang))
                .font(.title3.weight(.semibold))
                .foregroundStyle(Palette.ink)
            if !card.isEnglish {
                Text(spoken(card.pharmacist.english, "en"))
                    .font(.body)
                    .foregroundStyle(Palette.meta)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// A line VoiceOver reads in its own language.
    private func spoken(_ line: String, _ language: String) -> AttributedString {
        var text = AttributedString(line)
        text.languageIdentifier = language
        return text
    }
}
