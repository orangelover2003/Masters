import SwiftUI

/// The chart returns and the lantern for that story lights. If the island is now complete,
/// its coastline glows gold and the chapter can be read back.
struct LanternLitView: View {
    @EnvironmentObject var model: AppModel
    var summary: TideSummary
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var stage = 0
    @State private var shownLanterns = 0

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = model.language
        let island = summary.island
        let total = model.journal.lanterns(on: island)
        ZStack {
            Scrim(top: 0.45, bottom: 0.88)
            VStack(spacing: 0) {
                StorytellerChrome {
                    ChapterBadge(title: model.journal.chapterTitle(for: island), island: island.name(l))
                }
                Spacer()
                VStack(spacing: wide ? 20 : 14) {
                    if stage >= 1 {
                        Text(headline(l))
                            .font(TFont.chapter(wide ? 50 : 34))
                            .foregroundStyle(Palette.gold)
                            .multilineTextAlignment(.center)
                            .shadow(color: Palette.gold.opacity(0.5), radius: 26)
                            .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        LanternDots(lit: shownLanterns, size: wide ? 22 : 18)
                            .animation(.spring(response: 0.6, dampingFraction: 0.6), value: shownLanterns)
                        Text(island == .lighthouse
                             ? l.pick("\(total) of the lighthouse's five lanterns glow.", "Mae \(total) o bum llusern y goleudy'n disgleirio.")
                             : l.pick("\(total) lanterns now glow on \(island.name(l)). They never go out.", "Mae \(total) llusern yn disgleirio ar \(island.name(l)) nawr. Fyddan nhw byth yn diffodd."))
                            .font(TFont.body(wide ? 22 : 18))
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                    }
                    if stage >= 1 && !summary.keepsakes.isEmpty {
                        HStack(spacing: 18) {
                            ForEach(summary.keepsakes.prefix(5)) { k in
                                VStack(spacing: 6) {
                                    ShellView(kind: k.kind, size: wide ? 58 : 44)
                                    Text(k.name).font(TFont.body(16)).foregroundStyle(Palette.mist).lineLimit(1)
                                }
                                .frame(maxWidth: 120)
                            }
                        }
                        .transition(.opacity)
                    }
                    if stage >= 2 {
                        Text(glowLine(l))
                            .font(TFont.question(wide ? 32 : 24))
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 780)
                            .transition(.opacity.combined(with: .offset(y: 16)))
                    }
                    if stage >= 1 { buttons(l).transition(.opacity) }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, wide ? 40 : 24)
            }
        }
        .animation(.easeInOut(duration: 0.9), value: stage)
        .task { await choreograph() }
    }

    private func headline(_ l: Language) -> String {
        summary.storyCount > 1
            ? l.pick("\(summary.storyCount) new lanterns are lit", "Mae \(summary.storyCount) llusern newydd wedi'u goleuo")
            : l.pick("A new lantern is lit", "Mae llusern newydd wedi'i goleuo")
    }

    private func glowLine(_ l: Language) -> String {
        let name = summary.island.name(l)
        if summary.lighthouseLit {
            return l.pick("Your lighthouse is lit. Your words have become a letter.", "Mae eich goleudy wedi'i oleuo. Mae eich geiriau wedi troi'n llythyr.")
        }
        var line = l.pick("\(name) is glowing gold. Shall I read your chapter back to you?", "Mae \(name) yn disgleirio'n aur. Hoffech chi i mi ddarllen eich pennod yn ôl?")
        if summary.lighthouseOpened {
            line += " " + l.pick("And the lighthouse has opened its door.", "Ac mae'r goleudy wedi agor ei ddrws.")
        }
        return line
    }

    @ViewBuilder private func buttons(_ l: Language) -> some View {
        if summary.lighthouseLit {
            HStack(spacing: 12) {
                GlassButton(title: l.pick("Read my letter", "Darllen fy llythyr"), symbol: "envelope.open.fill", prominent: true) { model.openLetter() }
                GlassButton(title: l.pick("Back to the sea", "Yn ôl i'r môr"), symbol: "water.waves") { model.backToChart() }
            }
        } else if summary.becameGlowing {
            HStack(spacing: 12) {
                GlassButton(title: l.pick("Read it to me", "Darllenwch hi i mi"), symbol: "book.fill", prominent: true) { model.readBack(summary.island) }
                GlassButton(title: l.pick("Later", "Wedyn"), symbol: "water.waves") { model.backToChart() }
            }
        } else {
            GlassButton(title: l.pick("Back to the sea", "Yn ôl i'r môr"), symbol: "water.waves", prominent: true) { model.backToChart() }
        }
    }

    private func choreograph() async {
        let l = model.language
        let total = model.journal.lanterns(on: summary.island)
        shownLanterns = max(0, total - summary.storyCount)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        stage = 1
        for _ in 0..<summary.storyCount {
            shownLanterns = min(total, shownLanterns + 1)
            try? await Task.sleep(nanoseconds: 1_300_000_000)
        }
        await model.voice.say(headline(l) + (summary.island == .lighthouse ? "." : l.pick(" on \(summary.island.name(l)).", " ar \(summary.island.name(l)).")))
        if summary.becameGlowing || summary.lighthouseLit {
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            model.sounds.play(.island, volume: 0.7)
            stage = 2
            await model.voice.say(glowLine(l))
        }
    }
}
