import SwiftUI

/// Where to check whether a medicine is in stock: the country's own service, opened with the
/// name typed here where its address takes one. The web's `components/MedicineDialog.tsx`, with
/// the web's words (`Details`). The app itself knows nothing about stock, and says so.
///
/// A medicine's name is health information, so the field keeps it on the phone until the user
/// opens the link:
/// - it lives in this view's memory, and is gone when the sheet closes;
/// - it goes into one thing, the address the button opens, on the service the button names;
/// - the keyboard neither corrects it nor capitalises it, and nothing is logged or stored.
struct MedicineSheet: View {
    let provider: Details.Medicine.Provider
    let medicine: Details.Medicine
    /// The pharmacy the sheet was opened from: named in the steps, and called from the last line.
    let pharmacyName: String
    let phone: String?
    let onClose: () -> Void

    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL
    @State private var name = ""
    @FocusState private var fieldFocused: Bool
    /// The finger on the sheet: one that has dragged it presses nothing in it.
    @State private var finger = SheetFinger()

    private var language: Language { texts.language }
    private var service: Details.Medicine.ServiceTexts { provider.texts }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(medicine.texts.title(language))
                    .type(.body, 650, line: 1.25)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("medicine-title")
                RoundButton(icon: .close, label: texts.close) { finger.press(onClose) }
                    .accessibilityIdentifier("medicine-close")
            }
            .padding(EdgeInsets(top: 12, leading: 20, bottom: 10, trailing: 12))
            .overlay(alignment: .bottom) { Rectangle().fill(Palette.hair2).frame(height: 1) }
            ScrollView { parts }
                .scrollDismissesKeyboard(.interactively)
        }
        .follows(finger)
        .tint(Palette.action)
    }

    private var parts: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(service.intro(language))
                    .type(.b, line: 1.45)
                    .foregroundStyle(Palette.ink)
                // What to know of the service before leaving: who is missing from it, and what may stand in the way.
                if let limits {
                    Text(limits)
                        .type(.m, line: 1.45)
                        .foregroundStyle(Palette.ink2)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            if provider.takesMedicine {
                VStack(alignment: .leading, spacing: 6) {
                    Text(medicine.texts.label(language))
                        .type(.m, 650, line: 1.5)
                        .foregroundStyle(Palette.ink2)
                    TextField("", text: $name)
                        .type(.body)
                        .foregroundStyle(Palette.ink)
                        // What is typed is what the service gets: not corrected, not capitalised, not offered again.
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.go)
                        .focused($fieldFocused)
                        .onSubmit(open)
                        .onChange(of: name) { _, typed in
                            if typed.utf16.count > medicine.maxLength { name = String(decoding: Array(typed.utf16.prefix(medicine.maxLength)), as: UTF16.self) }
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: WebRadius.button, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: WebRadius.button, style: .continuous).strokeBorder(fieldFocused ? Palette.action : Palette.outline, lineWidth: 1.5))
                        .accessibilityLabel(medicine.texts.label(language))
                        .accessibilityIdentifier("medicine-field")
                    if let hint = service.hint {
                        Text(hint(language))
                            .type(.s, line: 1.45)
                            .foregroundStyle(Palette.meta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Button { finger.press(open) } label: {
                HStack(spacing: 10) {
                    Text(service.open(language))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // Leaves the app.
                    Icon(.external, size: 18)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("medicine-open")

            // Where the link lands is not yet the answer: the steps from there to this pharmacy's stock, in the site's own words.
            if let steps = service.steps {
                VStack(alignment: .leading, spacing: 6) {
                    Text(steps.lead(language))
                    ForEach(Array(stepLines(steps).enumerated()), id: \.offset) { index, line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(index + 1).")
                                .monospacedDigit()
                                .foregroundStyle(Palette.meta)
                            Text(line)
                        }
                    }
                }
                .type(.m, line: 1.45)
                .foregroundStyle(Palette.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("medicine-steps")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(provider.takesMedicine ? medicine.texts.sent(language).filling(["site": service.site(language)]) : medicine.texts.nothingSent(language))
                    .accessibilityIdentifier("medicine-sent")
                Text(confirm)
                    .tint(Palette.link)
            }
            .type(.s, line: 1.45)
            .foregroundStyle(Palette.meta)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(EdgeInsets(top: 18, leading: 20, bottom: 28, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The coverage, when not every pharmacy of the country reports to the service, and the service's own note.
    private var limits: String? {
        let coverage = provider.coverage.flatMap { medicine.texts.coverage[$0] }.map { $0(language) }
        let note = service.note.map { $0(language).filling(["date": texts.format.date(provider.checked)]) }
        let parts = [coverage, note].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// The three steps with the site's own words and the pharmacy's name in their places.
    private func stepLines(_ steps: Details.Medicine.Steps) -> [String] {
        var slots = (service.words ?? [:]).mapValues { $0(language) }
        slots["pharmacy"] = pharmacyName
        return [steps.pick, steps.press, steps.find].map { $0(language).filling(slots) }
    }

    /// "Varmista apteekista ennen kuin lähdet", with the pharmacy's number as a call where it has one.
    private var confirm: AttributedString {
        guard let phone, let call = Handoff.call(phone).flatMap(URL.init(string:)) else { return AttributedString(medicine.texts.confirm(language)) }
        let parts = medicine.texts.confirmCall(language).components(separatedBy: "{phone}")
        var text = AttributedString(parts.first ?? "")
        var number = AttributedString(phone)
        number.link = call
        number.underlineStyle = .single
        text.append(number)
        text.append(AttributedString(parts.dropFirst().joined(separator: phone)))
        return text
    }

    /// The link is opened: the one moment the name leaves the phone, to the service the button names.
    private func open() {
        guard let url = URL(string: provider.handoff(typed: name, maxLength: medicine.maxLength).url) else { return }
        openURL(url)
    }
}
