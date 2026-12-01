import SwiftUI

/// One view per state of the search.
struct RootView: View {
    @Environment(SearchModel.self) private var model

    var body: some View {
        switch model.phase {
        case .first, .locating, .searching:
            FirstView()
        case .results:
            ResultsView()
        case .problem(let problem):
            ProblemView(problem: problem)
        case .place(let problem):
            PlaceSearchView(problem: problem)
        }
    }
}

/// The first window: one sentence and two ways to a result, nothing asked until one is pressed.
struct FirstView: View {
    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts

    var body: some View {
        ScreenPage {
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 24)

                AppMark(size: 72)
                    .padding(.bottom, 28)

                Text(texts.headline)
                    .type(.headline, 700, line: 1.08, tracking: -0.02)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 28)

                Button {
                    Task { await model.search() }
                } label: {
                    HStack(spacing: 10) {
                        if busy { ProgressView().tint(Palette.onAction) }
                        Text(busyText ?? texts.locate)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle(large: true))
                .disabled(busy)

                // The other way to a result: a place's name, for when the position is not to be had or not wanted.
                Button {
                    model.openPlaceSearch()
                } label: {
                    Text(texts.searchPlace).frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryButtonStyle(large: true))
                .disabled(busy)
                .accessibilityIdentifier("open-place-search")
                .padding(.top, 10)

                Text(texts.privacy)
                    .type(.xs, line: 1.5)
                    .foregroundStyle(Palette.meta)
                    .padding(.top, 12)

                Spacer(minLength: 24)

                Text(texts.project)
                    .type(.xs, line: 1.5)
                    .foregroundStyle(Palette.meta)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var busy: Bool { model.phase == .locating || model.phase == .searching }

    private var busyText: String? {
        switch model.phase {
        case .locating: texts.locating
        case .searching: texts.searching
        default: nil
        }
    }
}

/// When something is in the way: what it is, what to do about it, and 112.
struct ProblemView: View {
    let problem: Problem

    @Environment(SearchModel.self) private var model
    @Environment(\.texts) private var texts
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScreenPage {
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 24)

                Text(texts.title(of: problem))
                    .type(.xl, 700, line: 1.15, tracking: -0.01)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                if let body = texts.body(of: problem) {
                    Text(body)
                        .type(.body, line: 1.45)
                        .foregroundStyle(Palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                }

                VStack(spacing: 10) {
                    if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                        Button {
                            openURL(settings)
                        } label: {
                            Text(texts.openSettings).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                    Button {
                        Task { await model.retry() }
                    } label: {
                        Text(texts.retry).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(problem == .denied ? AnyButtonStyle(SecondaryButtonStyle()) : AnyButtonStyle(PrimaryButtonStyle()))
                    // Nothing here, or no answer for this place: another place may have one.
                    Button {
                        model.openPlaceSearch()
                    } label: {
                        Text(model.searchedByName ? texts.searchElsewhere : texts.searchPlace).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, 28)

                EmergencyLink()
                    .padding(.top, 20)

                Spacer(minLength: 24)

                Text(texts.project)
                    .type(.xs, line: 1.5)
                    .foregroundStyle(Palette.meta)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A page of its own, as the first window and the problems are: it fills the screen, and scrolls
/// when its text is too large to fit. With the largest text sizes nothing is cut off; at the
/// usual sizes it stands as before, its spacers holding the content apart.
struct ScreenPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                content
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .frame(maxWidth: 520, minHeight: geometry.size.height, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Palette.paper.ignoresSafeArea())
    }
}

/// "Hätätilanteessa soita 112": a call link, wherever the app has no pharmacy to offer.
struct EmergencyLink: View {
    @Environment(\.texts) private var texts

    var body: some View {
        if let url = URL(string: "tel:112") {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Icon(.phone)
                    Text(texts.emergency).type(.body, 650).multilineTextAlignment(.leading)
                }
                .frame(minHeight: 44)
            }
            .tint(Palette.action)
        }
    }
}

// MARK: Buttons: a filled one and an outlined one, the web's (`components/Button.tsx`), no shadow

struct PrimaryButtonStyle: ButtonStyle {
    /// The one large button of the first window.
    var large = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        ButtonFace(label: configuration.label, large: large)
            .foregroundStyle(Palette.onAction)
            .background(configuration.isPressed ? Palette.actionPressed : Palette.action, in: RoundedRectangle(cornerRadius: large ? 14 : WebRadius.button, style: .continuous))
            .opacity(isEnabled ? 1 : 0.8)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: large ? 14 : WebRadius.button, style: .continuous)
        ButtonFace(label: configuration.label, large: large)
            .foregroundStyle(Palette.ink)
            .background(configuration.isPressed ? Palette.quiet : Palette.surface, in: shape)
            .overlay(shape.strokeBorder(Palette.outline, lineWidth: 1.5))
    }
}

/// A button's words and the room around them.
private struct ButtonFace<Label: View>: View {
    let label: Label
    let large: Bool

    var body: some View {
        label
            .type(large ? .large : .b, large ? 700 : 650, line: 1.2)
            // A label that doesn't fit on one line wraps, centred, rather than being cut off.
            .multilineTextAlignment(.center)
            .padding(.horizontal, large ? 28 : 16)
            .padding(.vertical, 8)
            .frame(minHeight: large ? 56 : 50)
    }
}

/// Lets a view pick one of two button styles.
struct AnyButtonStyle: ButtonStyle {
    private let body: (Configuration) -> AnyView

    init<Style: ButtonStyle>(_ style: Style) {
        body = { AnyView(style.makeBody(configuration: $0)) }
    }

    func makeBody(configuration: Configuration) -> some View {
        body(configuration)
    }
}
