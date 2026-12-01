import SwiftUI

/// Place search: a field and "Hae", for when the device's position is refused or can't be had,
/// or the user would rather name a place. The web's `components/PlaceSearch.tsx`: every location
/// problem lands here, with a note that starts with a heading; a name that isn't found stays in
/// the field and the view says which name it looked for. The search runs when the name is
/// submitted, never while it is typed. What it finds leads to the same results as a position.
struct PlaceSearchView: View {
    /// Why the user is here instead of on the map, when the device's position didn't work.
    let problem: Problem?

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @State private var query = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    model.closePlaceSearch()
                } label: {
                    HStack(spacing: 4) {
                        Icon(.back)
                        Text(texts.back).type(.b, 650)
                    }
                    .frame(minHeight: 44)
                }
                .disabled(busy)
                .padding(.bottom, 20)

                if let problem {
                    LocationNote(problem: problem)
                        .padding(.bottom, 28)
                }

                Text(texts.searchPlace)
                    .type(.title, 700, line: 1.1, tracking: -0.02)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 16)

                if let note = texts.lookupNote(model.lookup) {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(note.title)
                                .type(.m, 650, line: 1.45)
                                .accessibilityAddTraits(.isHeader)
                            Text(note.body)
                                .type(.m, line: 1.45)
                        }
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("lookup-note")
                        // A search that didn't answer: the same name again, in one press.
                        if case .timedOut(let name) = model.lookup {
                            Button {
                                query = name
                                Task { await model.searchPlace(name) }
                            } label: {
                                Text(texts.retry)
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            .accessibilityIdentifier("lookup-retry")
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.soonTint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.bottom, 16)
                }

                TextField(texts.placePlaceholder, text: $query)
                    .type(.body)
                    .foregroundStyle(Palette.ink)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($fieldFocused)
                    .onSubmit(submit)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(fieldFocused ? Palette.action : Palette.outline, lineWidth: 1.5))
                    .accessibilityLabel(texts.placeLabel)
                    .accessibilityIdentifier("place-field")
                    .disabled(busy)

                Button(action: submit) {
                    HStack(spacing: 10) {
                        if busy { ProgressView().tint(Palette.onAction) }
                        Text(busy ? texts.findingPlace : texts.placeSubmit)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle(large: true))
                .disabled(busy || query.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityIdentifier("place-submit")
                .padding(.top, 12)

                Text(texts.project)
                    .type(.xs, line: 1.5)
                    .foregroundStyle(Palette.meta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 40)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .frame(maxWidth: 520, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Palette.paper.ignoresSafeArea())
        .onChange(of: model.lookup) { _, lookup in
            // The name being looked for, or not found, stays in the field: also when it came from elsewhere than the keyboard.
            switch lookup {
            case .finding(let typed), .notFound(let typed), .timedOut(let typed): if query.isEmpty { query = typed }
            default: break
            }
        }
        .onAppear {
            // A name that wasn't found, or whose search didn't answer, stays in the field.
            switch model.lookup {
            case .finding(let typed), .notFound(let typed), .timedOut(let typed): query = typed
            default: break
            }
            // Opened by choice, the field is ready for typing. After a problem the note is read first.
            if problem == nil { fieldFocused = true }
        }
    }

    private var busy: Bool {
        if case .finding = model.lookup { true } else { false }
    }

    private func submit() {
        let name = query
        Task { await model.searchPlace(name) }
    }
}

/// Why the device's position didn't come, and what can be done about it, above the search.
private struct LocationNote: View {
    let problem: Problem

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(texts.title(of: problem))
                    .type(.m, 650, line: 1.45)
                    .accessibilityAddTraits(.isHeader)
                if let body = texts.body(of: problem) {
                    Text(body)
                        .type(.m, line: 1.45)
                }
            }
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)

            if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button {
                    openURL(settings)
                } label: {
                    Text(texts.openSettings)
                }
                .buttonStyle(SecondaryButtonStyle())
            } else {
                Button {
                    Task { await model.search() }
                } label: {
                    Text(texts.retry)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.sheet, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Palette.hair, lineWidth: 1))
        .accessibilityIdentifier("location-note")
    }
}
