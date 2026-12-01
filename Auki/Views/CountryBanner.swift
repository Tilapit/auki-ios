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
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var more: Bool?

    private var isOpen: Bool { more ?? startsOpen }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                Icon(.document, size: 24)
                    .foregroundStyle(Palette.link)
                    .padding(.top, 1)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(texts.bannerTitle)
                    .type(.body, 650, line: 1.5)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)

                homeControl
                    .padding(.top, 6)

                if let guide {
                    answers(guide)
                        .padding(.top, 10)
                    if let field = guide.field {
                        Text("\(Text(texts.bannerField).fontWeight(.semibold).foregroundStyle(Palette.ink)) \(field(texts.language))")
                            .type(.s, line: 1.45)
                            .foregroundStyle(Palette.ink2)
                            .padding(.top, 10)
                    }
                    Text(texts.bannerPharmacist)
                        .type(.s, line: 1.45)
                        .foregroundStyle(Palette.ink2)
                        .padding(.top, 8)

                    Button {
                        more = !isOpen
                    } label: {
                        HStack(spacing: 6) {
                            Text(texts.bannerMore)
                                .type(.m, 600)
                            Icon(isOpen ? .minus : .plus, size: 16)
                        }
                        .foregroundStyle(Palette.link)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                    .accessibilityIdentifier("banner-more")

                    if isOpen {
                        details(guide)
                    } else if let read = guide.allSources.compactMap({ guidance.sources[$0]?.checked }).max() {
                        Text(texts.sourcesRead(read))
                            .type(.s, line: 1.5)
                            .foregroundStyle(Palette.meta)
                    }
                } else {
                    Text(texts.bannerAsk)
                        .type(.m, line: 1.45)
                        .foregroundStyle(Palette.ink2)
                        .padding(.top, 6)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 14)
        // A section of the card, under a rule: one surface.
        .overlay(alignment: .top) { Rectangle().fill(Palette.hair2).frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("country-banner")
    }

    /// The country of the prescription: a label and the control that changes it, on one line where they fit.
    private var homeControl: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                homeLabel
                homeMenu
            }
            VStack(alignment: .leading, spacing: 4) {
                homeLabel
                homeMenu
            }
        }
    }

    private var homeLabel: some View {
        Text(texts.bannerHome)
            .type(.m, line: 1.5)
            .foregroundStyle(Palette.ink2)
            .accessibilityHidden(true)
    }

    /// A menu of the list, in the reader's own order, and "Muu maa".
    private var homeMenu: some View {
        Menu {
            Picker(texts.bannerHome, selection: Binding(get: { home ?? "" }, set: { onHome($0) })) {
                ForEach(guidance.homesInOrder(texts.language), id: \.code) { entry in
                    Text(entry.name(texts.language)).tag(entry.code)
                }
                Text(texts.bannerOther).tag(guidance.other)
            }
        } label: {
            HStack(spacing: 10) {
                Text(homeName)
                    .type(.m, 600)
                Icon(.chevron, size: 16)
                    .rotationEffect(.degrees(90))
            }
            .foregroundStyle(Palette.ink)
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(minHeight: 44)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: WebRadius.chip, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: WebRadius.chip, style: .continuous).strokeBorder(Palette.outline, lineWidth: 1))
        }
        .accessibilityLabel(texts.bannerHome)
        .accessibilityValue(homeName)
        .accessibilityIdentifier("banner-home")
    }

    private var homeName: String {
        if home == guidance.other { return texts.bannerOther }
        return guidance.homeEntry(home)?.name(texts.language) ?? texts.bannerChoose
    }

    /// Both answers, always: where one format does not work, the other is the way forward.
    private func answers(_ guide: Guidance.Guide) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach([(texts.bannerElectronic, guide.ePrescription), (texts.bannerPaper, guide.paper)], id: \.0) { term, answer in
                VStack(alignment: .leading, spacing: 0) {
                    Text(term)
                        .type(.s, line: 1.45)
                        .foregroundStyle(Palette.meta)
                    Text(answer.text(texts.language))
                        .type(.m, line: 1.45)
                        .foregroundStyle(Palette.ink)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func details(_ guide: Guidance.Guide) -> some View {
        VStack(alignment: .leading, spacing: 8) {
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
                .type(.s, 600, line: 1.45)
                .foregroundStyle(Palette.ink)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
                .id("banner-sources")
            ForEach(guide.allSources, id: \.self) { id in
                if let source = guidance.sources[id] {
                    Text(line(of: source))
                        .foregroundStyle(Palette.meta)
                        .tint(Palette.link)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .type(.s, line: 1.45)
        .foregroundStyle(Palette.ink2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("banner-details")
    }

    /// A source as one sentence: its name as a link, then its page's own date and the day it was read.
    private func line(of source: Guidance.Source) -> AttributedString {
        var name = AttributedString(source.label(texts.language))
        name.link = URL(string: source.url(texts.language))
        name.underlineStyle = .single
        return name + AttributedString(". \(texts.pageDated(updated: source.updated, checked: source.checked))")
    }
}
