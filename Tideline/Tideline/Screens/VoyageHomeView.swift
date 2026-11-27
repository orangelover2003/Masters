import SwiftUI

/// When the Lighthouse is lit, the chart animates a slow voyage past every island while Tideline
/// reads one line from each chapter: the whole life, told back in about two minutes.
struct VoyageHomeView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var current: IslandID?
    @State private var line: String?
    @State private var finished = false
    @State private var visited: [IslandID] = []
    @State private var journey: Task<Void, Never>?

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = model.language
        ZStack {
            Scrim(top: 0.35, bottom: 0.9)
            VStack(spacing: 0) {
                StorytellerChrome {
                    GlassButton(title: finished ? l.pick("Back to the sea", "Yn ôl i'r môr") : l.pick("Stop the voyage", "Stopio'r fordaith"), symbol: "water.waves") {
                        journey?.cancel()
                        model.voice.stop()
                        model.backToChart()
                    }
                }
                Spacer()
                VStack(spacing: wide ? 18 : 12) {
                    if finished {
                        Text(l.pick("Your whole voyage, told back.", "Eich mordaith gyfan, wedi'i hadrodd yn ôl."))
                            .font(TFont.chapter(wide ? 52 : 36))
                            .foregroundStyle(Palette.gold)
                            .multilineTextAlignment(.center)
                            .shadow(color: Palette.gold.opacity(0.5), radius: 30)
                            .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        Text(l.pick("Every lantern is still glowing. They never go out.", "Mae pob llusern yn dal i ddisgleirio. Fyddan nhw byth yn diffodd."))
                            .font(TFont.body(wide ? 24 : 19))
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                        GlassButton(title: l.pick("Back to the harbour", "Yn ôl i'r harbwr"), symbol: "house.lodge.fill", prominent: true) { model.backToShore() }
                    } else if let current {
                        Text(model.journal.chapterTitle(for: current))
                            .font(TFont.body(wide ? 20 : 17, bold: true))
                            .foregroundStyle(Palette.gold)
                            .textCase(.uppercase)
                            .kerning(2)
                            .id("title-\(current.rawValue)")
                            .transition(.opacity)
                        if let line {
                            Text("“\(line)”")
                                .font(TFont.chapter(wide ? 40 : 28))
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.center)
                                .lineSpacing(6)
                                .shadow(color: .black.opacity(0.6), radius: 14)
                                .frame(maxWidth: 860)
                                .id(line)
                                .transition(.opacity.combined(with: .offset(y: 18)))
                        }
                    }
                    progress
                        .padding(.top, 10)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, wide ? 50 : 30)
            }
        }
        .animation(.easeInOut(duration: 1.2), value: line)
        .animation(.easeInOut(duration: 1.2), value: finished)
        .onAppear { journey = Task { await sail() } }
        .onDisappear { journey?.cancel() }
    }

    private var progress: some View {
        HStack(spacing: 10) {
            ForEach(stops, id: \.self) { id in
                Circle()
                    .fill(visited.contains(id) ? Palette.gold : Color.white.opacity(0.2))
                    .frame(width: 10, height: 10)
                    .shadow(color: visited.contains(id) ? Palette.gold : .clear, radius: 6)
            }
        }
        .animation(.easeInOut, value: visited)
        .accessibilityHidden(true)
    }

    private var stops: [IslandID] {
        IslandID.moments.filter { !model.journal.stories(on: $0).isEmpty } + [.lighthouse]
    }

    private func sail() async {
        let l = model.language
        await model.world.glide(to: .chart, duration: 3)
        guard !Task.isCancelled else { return }
        await model.voice.say(l.pick("Let's sail home, past every island.", "Gadewch i ni hwylio adref, heibio pob ynys."))
        for id in stops {
            guard !Task.isCancelled else { return }
            current = id
            line = nil
            async let boat: Void = model.world.voyage(to: id)
            await model.world.glide(to: .island(id), duration: 4.2)
            _ = await boat
            guard !Task.isCancelled else { return }
            visited.append(id)
            let text: String? = id == .lighthouse
                ? BookEngine.letter(model.journal).sections.first?.text.components(separatedBy: "\n").first
                : BookEngine.voyageLine(model.journal, island: id)
            line = text
            if let text {
                await model.voice.say(text)
            }
            try? await Task.sleep(nanoseconds: 1_200_000_000)
        }
        guard !Task.isCancelled else { return }
        line = nil
        current = nil
        async let home: Void = model.world.voyage(to: nil)
        await model.world.glide(to: .finale, duration: 6)
        _ = await home
        guard !Task.isCancelled else { return }
        model.sounds.play(.island, volume: 0.7)
        finished = true
        await model.voice.say(l.pick("Your whole voyage, told back. Every lantern is still glowing.", "Eich mordaith gyfan, wedi'i hadrodd yn ôl. Mae pob llusern yn dal i ddisgleirio."))
    }
}
