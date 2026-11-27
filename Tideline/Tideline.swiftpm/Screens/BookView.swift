import SwiftUI

/// The text story view: every chapter in their own words. The storyteller decides what's
/// "just for me": those stories stay out of the family circle and the book.
struct BookView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var player = RecordingPlayer()
    @State private var bookURL: URL?
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let l = model.language
        let chapters = IslandID.allCases.filter { !model.journal.stories(on: $0).isEmpty }
        SheetScaffold(title: l.pick("Your book", "Eich llyfr"),
                      subtitle: chapters.isEmpty
                        ? l.pick("Your chapters will appear here as you tell your stories.", "Bydd eich penodau'n ymddangos yma wrth i chi adrodd eich straeon.")
                        : l.pick("Written only in your own words. Mark anything as “just for me” and it stays out of the family's book.",
                                 "Wedi'i ysgrifennu yn eich geiriau chi yn unig. Marciwch unrhyw beth yn “i mi yn unig” a bydd yn aros allan o lyfr y teulu.")) {
            if !chapters.isEmpty {
                HStack(spacing: 12) {
                    if let url = bookURL {
                        ShareLink(item: url) {
                            Label(l.pick("Share the book", "Rhannu'r llyfr"), systemImage: "square.and.arrow.up")
                                .font(TFont.body(20, bold: true)).foregroundStyle(Palette.abyss)
                                .padding(.horizontal, 22).frame(minHeight: Metrics.target)
                                .background(Capsule().fill(Palette.gold))
                        }
                    } else {
                        GlassButton(title: l.pick("Make the book", "Gwneud y llyfr"), symbol: "book.closed.fill", prominent: true) {
                            bookURL = BookEngine.makeBook(model.journal)
                        }
                    }
                }
            }
            ForEach(chapters) { island in
                chapter(island, l)
            }
        }
        .onDisappear { player.stop() }
    }

    private func chapter(_ island: IslandID, _ l: Language) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(island.name(l).uppercased())
                    .font(TFont.body(14, bold: true)).kerning(3)
                    .foregroundStyle(Palette.paperRule)
                Text(model.journal.chapterTitle(for: island))
                    .font(TFont.chapter(sizeClass == .regular ? 38 : 30))
                    .foregroundStyle(Palette.paperInk)
            }
            ForEach(model.journal.stories(on: island)) { story in
                storyCard(story, l)
            }
        }
        .padding(sizeClass == .regular ? 40 : 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PaperBackground())
    }

    private func storyCard(_ story: Story, _ l: Language) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(story.exchanges.filter { !$0.answer.trimmed.isEmpty }) { ex in
                VStack(alignment: .leading, spacing: 6) {
                    Text(ex.question)
                        .font(TFont.chapter(17))
                        .foregroundStyle(Palette.paperRule)
                    Text(ex.answer)
                        .font(TFont.serif(sizeClass == .regular ? 23 : 20))
                        .foregroundStyle(Palette.paperInk.opacity(story.justForMe ? 0.55 : 1))
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                    if ex.uncertain {
                        Label(l.pick("Written as heard", "Wedi'i ysgrifennu fel y'i clywyd"), systemImage: "ear")
                            .font(TFont.body(16)).foregroundStyle(Palette.paperRule)
                    }
                    if let rec = ex.recording {
                        Button { player.toggle(rec) } label: {
                            Label(player.playing == rec ? l.pick("Stop", "Stopio") : l.pick("Hear my own voice", "Clywed fy llais fy hun"),
                                  systemImage: player.playing == rec ? "stop.circle.fill" : "waveform.circle.fill")
                                .font(TFont.body(17, bold: true)).foregroundStyle(Palette.paperInk)
                                .padding(.horizontal, 16).frame(minHeight: 56)
                                .background(Capsule().fill(Palette.paperRule.opacity(0.18)))
                        }
                        .buttonStyle(SoftPressStyle())
                    }
                }
            }
            Button {
                if let i = model.journal.stories.firstIndex(where: { $0.id == story.id }) {
                    model.journal.stories[i].justForMe.toggle()
                }
            } label: {
                Label(story.justForMe ? l.pick("Just for me", "I mi yn unig") : l.pick("Shared with family", "Wedi'i rannu gyda'r teulu"),
                      systemImage: story.justForMe ? "lock.fill" : "person.2.fill")
                    .font(TFont.body(17, bold: true))
                    .foregroundStyle(story.justForMe ? Palette.paper : Palette.paperInk)
                    .padding(.horizontal, 18).frame(minHeight: 56)
                    .background(Capsule().fill(story.justForMe ? Palette.paperInk : Palette.paperRule.opacity(0.15)))
            }
            .buttonStyle(SoftPressStyle())
            .accessibilityHint(l.pick("Changes whether family can read this story.", "Newid a all y teulu ddarllen y stori hon."))
            Divider().overlay(Palette.paperRule.opacity(0.3)).padding(.top, 6)
        }
    }
}

/// "Signposting to Dementia Connect and Samaritans is always one tap away."
struct SupportView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let l = model.language
        SheetScaffold(title: l.pick("You're not on your own", "Dydych chi ddim ar eich pen eich hun"),
                      subtitle: l.pick("If something feels heavy, these people are kind and ready to listen.",
                                       "Os oes rhywbeth yn teimlo'n drwm, mae'r bobl hyn yn garedig ac yn barod i wrando.")) {
            supportCard(title: "Samaritans", detail: l.pick("Free, any time, day or night", "Am ddim, unrhyw bryd, ddydd neu nos"), number: "116 123")
            supportCard(title: l.pick("Samaritans Welsh language line", "Llinell Gymraeg y Samariaid"), detail: l.pick("Free", "Am ddim"), number: "0808 164 0123")
            supportCard(title: "Dementia Connect", detail: l.pick("Alzheimer's Society support line", "Llinell gymorth Cymdeithas Alzheimer's"), number: "0333 150 3456")
            if !model.journal.familyContact.trimmed.isEmpty {
                Text(l.pick("You can also ask \(model.journal.familyContact) to sit with you for a while.",
                            "Gallwch hefyd ofyn i \(model.journal.familyContact) eistedd gyda chi am ychydig."))
                    .font(TFont.body(22)).foregroundStyle(Palette.ink)
            }
        }
    }

    private func supportCard(title: String, detail: String, number: String) -> some View {
        let digits = number.filter(\.isNumber)
        return HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(TFont.body(26, bold: true)).foregroundStyle(Palette.ink)
                Text(detail).font(TFont.body(19)).foregroundStyle(Palette.mist)
            }
            Spacer()
            if let url = URL(string: "tel:\(digits)") {
                Link(destination: url) {
                    Label(number, systemImage: "phone.fill")
                        .font(TFont.body(22, bold: true))
                        .foregroundStyle(Palette.abyss)
                        .padding(.horizontal, 22)
                        .frame(minHeight: Metrics.target)
                        .background(Capsule().fill(Palette.seafoam))
                }
            }
        }
        .padding(24)
        .background(GlassBackground(corner: 26))
    }
}
