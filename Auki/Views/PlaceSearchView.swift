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
        DuskScene(low: true) {
            Button {
                model.closePlaceSearch()
            } label: {
                Icon(.back, size: 24)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, -10)
            .accessibilityLabel(texts.back)
            .disabled(busy)
        } content: {
            VStack(alignment: .leading, spacing: 18) {
                Text(texts.searchPlace)
                    .type(.title, 700, line: 1.1, tracking: -0.02)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                form
                if busy {
                    Text(texts.findingPlace)
                        .type(.m, 650, line: 1.5)
                        .foregroundStyle(Palette.duskSoft)
                }
                // The latest thing that happened is the one shown: the search's answer, else why the position didn't come.
                if let note = texts.lookupNote(model.lookup) {
                    lookupNote(note)
                } else if let problem, !busy {
                    LocationNote(problem: problem)
                }
            }
        } actions: {
            EmptyView()
        }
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

    private var form: some View {
        HStack(spacing: 8) {
            TextField("", text: $query, prompt: Text(texts.placePlaceholder).foregroundStyle(Color(rgb: 0x56657D)))
                .type(.body)
                .foregroundStyle(Palette.navy)
                .tint(Color(rgb: 0x2F5CA6))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($fieldFocused)
                .onSubmit(submit)
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityLabel(texts.placeLabel)
                .accessibilityIdentifier("place-field")
                .disabled(busy)
            Button(action: submit) {
                if busy { ProgressView().tint(.white) } else { Text(texts.placeSubmit) }
            }
            .buttonStyle(DuskSubmitStyle())
            .disabled(busy)
            .accessibilityIdentifier("place-submit")
        }
    }

    private func lookupNote(_ note: (title: String, body: String)) -> some View {
        DuskNote {
            VStack(alignment: .leading, spacing: 0) {
                Text(note.title)
                    .type(.m, 650, line: 1.45)
                    .accessibilityAddTraits(.isHeader)
                Text(note.body)
                    .type(.m, line: 1.45)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("lookup-note")
            // A search that didn't answer: the same name again, in one press.
            if case .timedOut(let name) = model.lookup {
                NoteButton(title: texts.retry) {
                    query = name
                    Task { await model.searchPlace(name) }
                }
                .accessibilityIdentifier("lookup-retry")
            }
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

/// Why the device's position didn't come, and what can be done about it, under the search.
private struct LocationNote: View {
    let problem: Problem

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL

    var body: some View {
        DuskNote {
            VStack(alignment: .leading, spacing: 0) {
                Text(texts.title(of: problem))
                    .type(.m, 650, line: 1.45)
                    .accessibilityAddTraits(.isHeader)
                if let body = texts.body(of: problem) {
                    Text(body)
                        .type(.m, line: 1.45)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                NoteButton(title: texts.openSettings) { openURL(settings) }
            } else {
                NoteButton(title: texts.retry) { Task { await model.search() } }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("location-note")
    }
}

/// A note's one way on: underlined words, as the web's.
private struct NoteButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .underline()
                .type(.m, 650)
                .foregroundStyle(.white)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -10)
    }
}
