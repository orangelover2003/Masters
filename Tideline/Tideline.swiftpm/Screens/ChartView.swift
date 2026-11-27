import SwiftUI

/// The sea chart: the islands, the lanterns lit so far, and a gently highlighted suggestion.
struct ChartView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var anchors: [IslandID: CGPoint] = [:]
    @State private var labelsShown = false
    private let tick = Timer.publish(every: 0.12, on: .main, in: .common).autoconnect()

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = model.language
        let suggested = model.journal.suggestedIsland
        ZStack {
            Scrim(top: 0.45, bottom: 0.8)

            // Island names float above the islands, each one a large target.
            // (Laid out full-screen, matching the 3D view's coordinates.)
            ZStack {
                ForEach(IslandID.allCases) { id in
                    if let p = anchors[id] {
                        IslandLabel(id: id, suggested: id == suggested)
                            .position(x: p.x, y: p.y - (wide ? 34 : 26))
                            .opacity(labelsShown ? 1 : 0)
                            .scaleEffect(labelsShown ? 1 : 0.85)
                            .animation(.spring(response: 0.8, dampingFraction: 0.75).delay(Double(IslandID.allCases.firstIndex(of: id) ?? 0) * 0.06), value: labelsShown)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .animation(.linear(duration: 0.12), value: anchors)

            VStack(spacing: 0) {
                StorytellerChrome {
                    if model.journal.lighthouseLit {
                        GlassButton(title: l.pick("The Voyage Home", "Y Daith Adref"), symbol: "sailboat.fill", prominent: true) { model.startVoyageHome() }
                    } else {
                        GlassButton(title: l.pick("Back to shore", "Yn ôl i'r lan"), symbol: "house.lodge.fill") { model.backToShore() }
                    }
                }
                Spacer()

                VStack(spacing: 14) {
                    if let hint = model.chartHint {
                        Text(hint)
                            .font(TFont.question(wide ? 28 : 22))
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24).padding(.vertical, 14)
                            .background(GlassBackground(corner: 24))
                            .transition(.opacity)
                    }
                    HStack(alignment: .center, spacing: wide ? 22 : 12) {
                        OrbView(mood: model.ambientMood, size: wide ? 92 : 72, energy: model.orbEnergy,
                                action: { model.chooseByVoice() },
                                label: l.pick("Tell Tideline where to sail", "Dweud wrth Tideline ble i hwylio"))
                            .frame(width: wide ? 120 : 92, height: wide ? 120 : 92)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(model.voice.isSpeaking ? model.voice.caption
                                 : (model.listener.isListening ? (model.listener.transcript.isEmpty ? l.pick("I'm listening…", "Rwy'n gwrando…") : model.listener.transcript)
                                    : l.pick("Touch an island, or tap the light and tell me where to go.", "Cyffyrddwch ag ynys, neu tapiwch y golau a dweud ble i fynd.")))
                                .font(TFont.body(wide ? 22 : 18))
                                .foregroundStyle(model.listener.isListening ? Palette.seafoam : Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            GlassButton(title: l.pick("Sail to \(suggested.name(l))", "Hwylio i \(suggested.name(l))"), symbol: "sailboat.fill", prominent: true) {
                                model.choose(suggested)
                            }
                        }
                    }
                    .padding(wide ? 20 : 14)
                    .background(GlassBackground(corner: 30))
                    .frame(maxWidth: 720)

                    HarbourBar()
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 18)
            }
        }
        .onReceive(tick) { _ in
            let next = model.world.screenAnchors()
            if next != anchors { anchors = next }
        }
        .onAppear {
            Task {
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                labelsShown = true
            }
        }
        .animation(.easeInOut(duration: 0.5), value: model.chartHint)
    }
}

/// An island's name with its five lanterns. A big, gentle target.
struct IslandLabel: View {
    @EnvironmentObject var model: AppModel
    var id: IslandID
    var suggested: Bool
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let l = model.language
        let lit = model.journal.lanterns(on: id)
        let glowing = model.journal.isGlowing(id)
        let closed = id == .lighthouse && !model.journal.lighthouseOpen
        Button { model.choose(id) } label: {
            VStack(spacing: 6) {
                Text(id.name(l))
                    .font(TFont.chapter(sizeClass == .regular ? 24 : 18))
                    .foregroundStyle(glowing ? Palette.gold : Palette.ink)
                if closed {
                    Text(l.pick("Opens when four islands glow", "Yn agor pan fydd pedair ynys yn disgleirio"))
                        .font(TFont.body(16))
                        .foregroundStyle(Palette.mist)
                } else {
                    LanternDots(lit: lit, size: sizeClass == .regular ? 11 : 9)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(minHeight: Metrics.target)
            .background(
                Capsule()
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(Capsule().fill(Palette.abyss.opacity(0.35)))
                    .overlay(Capsule().strokeBorder(suggested ? Palette.gold.opacity(0.9) : Color.white.opacity(0.15), lineWidth: suggested ? 2 : 1))
                    .shadow(color: suggested ? Palette.gold.opacity(0.5) : .clear, radius: 14)
            )
        }
        .buttonStyle(SoftPressStyle())
        .accessibilityLabel(accessibility(l, lit: lit, closed: closed))
    }

    private func accessibility(_ l: Language, lit: Int, closed: Bool) -> String {
        if closed { return l.pick("\(id.name(l)). Opens when four islands glow.", "\(id.name(l)). Yn agor pan fydd pedair ynys yn disgleirio.") }
        return l.pick("\(id.name(l)). \(lit) of 5 lanterns lit.", "\(id.name(l)). \(lit) o 5 llusern wedi'u goleuo.")
    }
}

/// The boat crossing the water, with the chapter ahead.
struct SailingView: View {
    @EnvironmentObject var model: AppModel
    var island: IslandID
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var shown = false

    var body: some View {
        let l = model.language
        ZStack {
            Scrim(top: 0.4, bottom: 0.6)
            VStack(spacing: 0) {
                StorytellerChrome { EmptyView() }
                Spacer()
                VStack(spacing: 10) {
                    Text(l.pick("Sailing to", "Yn hwylio i"))
                        .font(TFont.body(sizeClass == .regular ? 22 : 18))
                        .foregroundStyle(Palette.mist)
                    Text(island.name(l))
                        .font(TFont.chapter(sizeClass == .regular ? 64 : 44))
                        .foregroundStyle(Palette.gold)
                        .shadow(color: Palette.gold.opacity(0.4), radius: 24)
                    Text(island.chapter(l))
                        .font(TFont.body(sizeClass == .regular ? 22 : 18))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Metrics.gutter)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 20)
                Spacer().frame(height: 120)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.4).delay(0.4)) { shown = true } }
    }
}
