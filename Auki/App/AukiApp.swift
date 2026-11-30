import SwiftUI

@main
struct AukiApp: App {
    #if DEBUG
    @State private var model = SearchModel(walking: DebugOptions.walking, walkingWait: DebugOptions.walkingWait)
    #else
    @State private var model = SearchModel()
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.texts, Texts(.current))
                .tint(Palette.action)
                #if DEBUG
                .task { await DebugOptions.apply(to: model) }
                #endif
        }
    }
}
