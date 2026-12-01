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
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var name = ""
    @FocusState private var fieldFocused: Bool
    /// The finger on the sheet: one that has dragged it presses nothing in it.
    @State private var finger = SheetFinger()

    private var language: Language { texts.language }
    private var service: Details.Medicine.ServiceTexts { provider.texts }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 8) {
                    Text(medicine.texts.title(language))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("medicine-title")
                    Spacer(minLength: 0)
                    Button { finger.press(onClose) } label: {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.bold))
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                            .foregroundStyle(Palette.ink)
                            .frame(width: 32, height: 32)
                            .background(Palette.selected, in: Circle())
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(texts.close)
                    .accessibilityIdentifier("medicine-close")
                    .padding(.top, -6)
                    .padding(.trailing, -6)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(service.intro(language))
                        .font(.body)
                        .foregroundStyle(Palette.ink)
                    // What to know of the service before leaving: who is missing from it, and what may stand in the way.
                    if let limits {
                        Text(limits)
                            .font(.subheadline)
                            .foregroundStyle(Palette.meta)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)

                if provider.takesMedicine {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(medicine.texts.label(language))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                        TextField("", text: $name)
                            .font(.body)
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
                            .padding(.horizontal, 16)
                            .frame(minHeight: 52)
                            .background(Palette.sheet, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(fieldFocused ? Palette.action : Palette.outline, lineWidth: 1.5))
                            .accessibilityLabel(medicine.texts.label(language))
                            .accessibilityIdentifier("medicine-field")
                        if let hint = service.hint {
                            Text(hint(language))
                                .font(.footnote)
                                .foregroundStyle(Palette.meta)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Button { finger.press(open) } label: {
                    HStack(spacing: 10) {
                        Text(service.open(language))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        // Leaves the app.
                        Image(systemName: "arrow.up.forward.square")
                    }
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("medicine-open")

                // Where the link lands is not yet the answer: the steps from there to this pharmacy's stock, in the site's own words.
                if let steps = service.steps {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(steps.lead(language))
                        ForEach(Array(stepLines(steps).enumerated()), id: \.offset) { index, line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(index + 1).").monospacedDigit()
                                Text(line)
                            }
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("medicine-steps")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(provider.takesMedicine ? medicine.texts.sent(language).filling(["site": service.site(language)]) : medicine.texts.nothingSent(language))
                        .accessibilityIdentifier("medicine-sent")
                    Text(confirm)
                        .tint(Palette.action)
                }
                .font(.footnote)
                .foregroundStyle(Palette.meta)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .follows(finger)
        .tint(Palette.action)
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
