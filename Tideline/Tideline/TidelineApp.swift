import SwiftUI

@main
struct TidelineApp: App {
    @StateObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        TFont.registerBundledFonts()
        _model = StateObject(wrappedValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .tint(Palette.gold)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                model.saveNow()
            }
        }
    }
}
