import SwiftUI
import QuartzCore

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            WorldView(world: model.world) { hit in model.handle(hit) }
                .ignoresSafeArea()

            Group {
                switch model.screen {
                case .welcome:
                    WelcomeFlow()
                case .arrival:
                    ArrivalView()
                case .chart:
                    ChartView()
                case .sailing(let island):
                    SailingView(island: island)
                case .tide:
                    if let tide = model.tide { TideView(session: tide) }
                case .lanternLit:
                    if let summary = model.lastTide { LanternLitView(summary: summary) }
                case .readback(let island):
                    ChapterReadbackView(island: island)
                case .letter:
                    LetterForwardView()
                case .voyageHome:
                    VoyageHomeView()
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 1.02)))
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .fullScreenCover(item: $model.sheet) { sheet in
            Group {
                switch sheet {
                case .keepsakes: KeepsakeCabinetView()
                case .crew: CrewView()
                case .book: BookView()
                case .family: FamilyCornerView()
                case .support: SupportView()
                }
            }
            .environmentObject(model)
        }
    }
}

/// Top-of-screen chrome shared by the storyteller's screens.
struct StorytellerChrome<Trailing: View>: View {
    @EnvironmentObject var model: AppModel
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top) {
            OrientationStrip(language: model.language, place: model.journal.place)
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, 12)
    }
}

/// The row of always-visible places to go: no hidden menus.
struct HarbourBar: View {
    @EnvironmentObject var model: AppModel
    var showFamily = true

    var body: some View {
        let l = model.language
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { buttons(l) }
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    GlassButton(title: l.pick("Keepsakes", "Trysorau"), symbol: "seal.fill") { model.sheet = .keepsakes }
                    GlassButton(title: l.pick("Crew", "Criw"), symbol: "person.2.fill") { model.sheet = .crew }
                }
                HStack(spacing: 10) {
                    GlassButton(title: l.pick("Your book", "Eich llyfr"), symbol: "book.closed.fill") { model.sheet = .book }
                    if showFamily {
                        GlassButton(title: l.pick("Family", "Teulu"), symbol: "house.fill") { model.sheet = .family }
                    }
                }
            }
        }
    }

    @ViewBuilder private func buttons(_ l: Language) -> some View {
        GlassButton(title: l.pick("Keepsakes", "Trysorau"), symbol: "seal.fill") { model.sheet = .keepsakes }
        GlassButton(title: l.pick("Crew", "Criw"), symbol: "person.2.fill") { model.sheet = .crew }
        GlassButton(title: l.pick("Your book", "Eich llyfr"), symbol: "book.closed.fill") { model.sheet = .book }
        if showFamily {
            GlassButton(title: l.pick("Family", "Teulu"), symbol: "house.fill") { model.sheet = .family }
        }
    }
}

extension AppModel {
    /// What the orb should look like right now, outside a tide.
    var ambientMood: OrbView.Mood {
        if listener.isListening { return .listening }
        if voice.isSpeaking { return .speaking }
        return .resting
    }

    func orbEnergy() -> Float {
        if listener.isListening { return listener.level }
        if voice.isSpeaking {
            let since = CACurrentMediaTime() - voice.lastWordTime
            return Float(0.25 + 0.75 * exp(-since * 3.2))
        }
        return 0
    }
}
