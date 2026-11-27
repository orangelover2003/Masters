import SwiftUI
import AVFoundation

/// Plays back the original recordings: the voice archive.
@MainActor
final class RecordingPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var playing: String?
    private var player: AVAudioPlayer?

    func toggle(_ name: String) {
        if playing == name { stop(); return }
        stop()
        guard let p = try? AVAudioPlayer(contentsOf: JournalStore.recordingURL(name)) else { return }
        p.delegate = self
        p.volume = 1
        p.play()
        player = p
        playing = name
    }

    func stop() {
        player?.stop()
        player = nil
        playing = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playing = nil }
    }
}

/// When an island is lit, Tideline reads that chapter aloud in the person's own words.
struct ChapterReadbackView: View {
    @EnvironmentObject var model: AppModel
    var island: IslandID
    @Environment(\.horizontalSizeClass) private var sizeClass
    @StateObject private var player = RecordingPlayer()
    @State private var reading: UUID?
    @State private var readingTask: Task<Void, Never>?
    @State private var pageShown = false

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = model.language
        let passages = BookEngine.passages(model.journal, island: island, includePrivate: true)
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 14) {
                StorytellerChrome {
                    GlassButton(title: l.pick("Back to the sea", "Yn ôl i'r môr"), symbol: "water.waves") {
                        stopReading()
                        model.backToChart()
                    }
                }
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: wide ? 26 : 18) {
                            Text(island.name(l).uppercased())
                                .font(TFont.body(14, bold: true))
                                .kerning(3)
                                .foregroundStyle(Palette.paperRule)
                            Text(model.journal.chapterTitle(for: island))
                                .font(TFont.chapter(wide ? 46 : 34))
                                .foregroundStyle(Palette.paperInk)
                                .multilineTextAlignment(.center)
                            Ornament()
                            ForEach(passages) { p in
                                passage(p, l).id(p.id)
                            }
                            Ornament().padding(.top, 8)
                        }
                        .padding(wide ? 56 : 28)
                        .background(PaperBackground())
                        .padding(.horizontal, wide ? 60 : 16)
                        .padding(.vertical, 10)
                        .rotation3DEffect(.degrees(pageShown ? 0 : 18), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.5)
                        .opacity(pageShown ? 1 : 0)
                    }
                    .onChange(of: reading) { _, id in
                        guard let id else { return }
                        withAnimation(.easeInOut(duration: 0.8)) { proxy.scrollTo(id, anchor: .center) }
                    }
                }
                .frame(maxWidth: 900)
                HStack(spacing: 12) {
                    if reading == nil {
                        GlassButton(title: l.pick("Read it to me", "Darllenwch hi i mi"), symbol: "speaker.wave.2.fill", prominent: true) { startReading(passages) }
                    } else {
                        GlassButton(title: l.pick("Stop reading", "Stopio darllen"), symbol: "stop.fill") { stopReading() }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 1.1, dampingFraction: 0.85).delay(0.3)) { pageShown = true }
            startReading(passages)
        }
        .onDisappear { stopReading(); player.stop() }
    }

    private func passage(_ p: BookEngine.Passage, _ l: Language) -> some View {
        let active = reading == p.id
        return VStack(alignment: .leading, spacing: 8) {
            Text(p.question)
                .font(TFont.chapter(wide ? 18 : 16))
                .foregroundStyle(Palette.paperRule)
            Text(p.text)
                .font(TFont.serif(wide ? 26 : 21))
                .foregroundStyle(Palette.paperInk)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                if p.uncertain {
                    Label(l.pick("Written as heard", "Wedi'i ysgrifennu fel y'i clywyd"), systemImage: "ear")
                        .font(TFont.body(16))
                        .foregroundStyle(Palette.paperRule)
                }
                if let rec = p.recording {
                    Button {
                        stopReading()
                        player.toggle(rec)
                    } label: {
                        Label(player.playing == rec ? l.pick("Stop", "Stopio") : l.pick("Hear my own voice", "Clywed fy llais fy hun"),
                              systemImage: player.playing == rec ? "stop.circle.fill" : "waveform.circle.fill")
                            .font(TFont.body(18, bold: true))
                            .foregroundStyle(Palette.paperInk)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 56)
                            .background(Capsule().fill(Palette.paperRule.opacity(0.18)))
                    }
                    .buttonStyle(SoftPressStyle())
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(active ? Palette.gold.opacity(0.22) : .clear))
        .animation(.easeInOut(duration: 0.5), value: active)
    }

    private func startReading(_ passages: [BookEngine.Passage]) {
        stopReading()
        let title = model.journal.chapterTitle(for: island)
        readingTask = Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            await model.voice.say(title)
            for p in passages {
                guard !Task.isCancelled else { return }
                reading = p.id
                await model.voice.say(p.text)
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            reading = nil
        }
    }

    private func stopReading() {
        readingTask?.cancel()
        readingTask = nil
        reading = nil
        model.voice.stop()
    }
}
