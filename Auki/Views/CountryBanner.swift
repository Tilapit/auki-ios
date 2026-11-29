import SwiftUI

/// "Resepti kotimaasta?" A section of the results wherever the prescription's country is not
/// the pharmacy's: the web's `components/CountryBanner.tsx`.
///
/// - The country the prescription is from, as the device's region suggests it, in one control
///   that changes it. Nobody is asked: the control is there for whoever the guess is wrong for.
/// - Two answers, each one sentence: the electronic prescription and the paper one, as the web
///   says them (`Shared/guidance.json`).
/// - What the research trip met at this country's counters, under a label that says it was
///   with prescriptions from Finland.
/// - Behind one button: the conditions, what a paper prescription has to show, and every
///   source with the date of its page and the day it was read.
struct CountryBanner: View {
    let guidance: Guidance
    let home: String?
    let onHome: (String) -> Void
    let guide: Guidance.Guide?
    var startsOpen = false

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @State private var more: Bool?
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 22

    private var isOpen: Bool { more ?? startsOpen }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "doc.text")
                .font(.system(size: iconSize))
                .foregroundStyle(Palette.action)
                .accessibilityHidden(true)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 12) {
                Text(texts.bannerTitle)
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)

                homeControl

                if let guide {
                    answers(guide)
                    if let field = guide.field {
                        Text("\(Text(texts.bannerField).fontWeight(.semibold)) \(field(texts.language))")
                            .font(.subheadline)
                            .foregroundStyle(Palette.ink)
                    }
                    Text(texts.bannerPharmacist)
                        .font(.subheadline)
                        .foregroundStyle(Palette.meta)

                    Button {
                        more = !isOpen
                    } label: {
                        HStack(spacing: 6) {
                            Text(texts.bannerMore)
                            Image(systemName: isOpen ? "minus" : "plus").font(.footnote.weight(.bold))
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("banner-more")

                    if isOpen {
                        details(guide)
                    } else if let read = guide.allSources.compactMap({ guidance.sources[$0]?.checked }).max() {
                        Text(texts.sourcesRead(read))
                            .font(.footnote)
                            .foregroundStyle(Palette.meta)
                    }
                } else {
                    Text(texts.bannerAsk)
                        .font(.subheadline)
                        .foregroundStyle(Palette.ink)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(Palette.sheet, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Palette.hair, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("country-banner")
    }

    /// The country of the prescription: a menu of the list, in the reader's own order, and "Muu maa".
    private var homeControl: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(texts.bannerHome)
                .font(.subheadline)
                .foregroundStyle(Palette.meta)
            Menu {
                Picker(texts.bannerHome, selection: Binding(get: { home ?? "" }, set: { onHome($0) })) {
                    ForEach(guidance.homesInOrder(texts.language), id: \.code) { entry in
                        Text(entry.name(texts.language)).tag(entry.code)
                    }
                    Text(texts.bannerOther).tag(guidance.other)
                }
            } label: {
                HStack(spacing: 6) {
                    Text(homeName)
                        .font(.body.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                }
                .frame(minHeight: 44)
            }
            .accessibilityLabel(texts.bannerHome)
            .accessibilityValue(homeName)
            .accessibilityIdentifier("banner-home")
        }
    }

    private var homeName: String {
        if home == guidance.other { return texts.bannerOther }
        return guidance.homeEntry(home)?.name(texts.language) ?? texts.bannerChoose
    }

    /// Both answers, always: where one format does not work, the other is the way forward.
    private func answers(_ guide: Guidance.Guide) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach([(texts.bannerElectronic, guide.ePrescription), (texts.bannerPaper, guide.paper)], id: \.0) { term, answer in
                VStack(alignment: .leading, spacing: 2) {
                    Text(term)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.meta)
                    Text(answer.text(texts.language))
                        .font(.body)
                        .foregroundStyle(Palette.ink)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func details(_ guide: Guidance.Guide) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(guide.allNotes.enumerated()), id: \.offset) { _, note in
                Text(note.text(texts.language))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if guide.paper.status == "recognised" {
                Text(texts.bannerRequired)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(guidance.required, id: \.self) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: "•")
                            Text(item(texts.language))
                        }
                    }
                }
            }
            Text(texts.bannerSources)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
                .id("banner-sources")
            ForEach(guide.allSources, id: \.self) { id in
                if let source = guidance.sources[id] {
                    VStack(alignment: .leading, spacing: 2) {
                        if let url = URL(string: source.url(texts.language)) {
                            Link(destination: url) {
                                Text(source.label(texts.language))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Palette.action)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            Text(source.label(texts.language)).font(.subheadline.weight(.semibold))
                        }
                        Text(texts.pageDated(updated: source.updated, checked: source.checked))
                            .font(.footnote)
                            .foregroundStyle(Palette.meta)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("banner-details")
    }
}

/// "Näytä apteekissa": the row that opens the counter card, under the card of the pharmacy it is for.
struct CounterRow: View {
    let inLanguage: String
    let action: () -> Void

    @Environment(\.texts) private var texts

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.portrait.on.rectangle.portrait")
                    .font(.title3)
                    .foregroundStyle(Palette.action)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(texts.showAtCounter)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    Text(texts.counterCardIn(inLanguage))
                        .font(.subheadline)
                        .foregroundStyle(Palette.meta)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.meta)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.outline, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(texts.showAtCounterLabel(inLanguage))
        .accessibilityIdentifier("show-at-counter")
    }
}
