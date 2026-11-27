import SwiftUI

/// The Lighthouse answers become a letter in the person's own words, to whoever they choose.
/// It is the most important thing Tideline produces.
struct LetterForwardView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var choosing = false
    @State private var customName = ""
    @State private var exportURL: URL?
    @State private var reading = false
    @State private var unfolded = false

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = model.language
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 14) {
                StorytellerChrome {
                    GlassButton(title: l.pick("Back to the sea", "Yn ôl i'r môr"), symbol: "water.waves") {
                        model.voice.stop()
                        model.backToChart()
                    }
                }
                if choosing || (!hasChosen && model.journal.letterRecipient.trimmed.isEmpty) {
                    chooser(l)
                } else {
                    letterPage(l)
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 1.2, dampingFraction: 0.8).delay(0.3)) { unfolded = true }
        }
        .onDisappear { model.voice.stop() }
    }

    @State private var hasChosen = false

    private func chooser(_ l: Language) -> some View {
        let people = Array(Set([model.journal.familyContact.trimmed].filter { !$0.isEmpty } + model.journal.crew.prefix(8).map(\.name))).sorted()
        return VStack(spacing: 20) {
            Spacer()
            Text(l.pick("Who would you like this letter to be for?", "I bwy hoffech chi i'r llythyr hwn fod?"))
                .font(TFont.question(wide ? 38 : 28))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            FlowRow(items: people) { name in
                GlassButton(title: name, symbol: "heart.fill") { pick(name) }
            }
            GlassButton(title: l.pick("Everyone who comes after me", "Pawb sy'n dod ar fy ôl"), symbol: "person.3.fill") { pick("") }
            HStack(spacing: 12) {
                TextField("", text: $customName, prompt: Text(l.pick("Someone else…", "Rhywun arall…")).foregroundColor(Palette.faint))
                    .font(TFont.body(24))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 60)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.08)))
                GlassButton(title: l.pick("For them", "Iddyn nhw"), symbol: "checkmark", prominent: true) { pick(customName) }
                    .disabled(customName.trimmed.isEmpty)
                    .opacity(customName.trimmed.isEmpty ? 0.5 : 1)
            }
            .frame(maxWidth: 620)
            Spacer()
        }
        .padding(.horizontal, Metrics.gutter)
        .onAppear {
            Task { await model.voice.say(l.pick("Who would you like this letter to be for?", "I bwy hoffech chi i'r llythyr hwn fod?")) }
        }
    }

    private func pick(_ name: String) {
        model.journal.letterRecipient = name.trimmed
        hasChosen = true
        choosing = false
        exportURL = nil
    }

    private func letterPage(_ l: Language) -> some View {
        let letter = BookEngine.letter(model.journal)
        return VStack(spacing: 14) {
            ScrollView {
                VStack(alignment: .leading, spacing: wide ? 22 : 16) {
                    Text(letter.greeting)
                        .font(TFont.chapter(wide ? 34 : 26))
                        .foregroundStyle(Palette.paperInk)
                    ForEach(letter.sections, id: \.heading) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.heading)
                                .font(TFont.chapter(wide ? 18 : 16))
                                .foregroundStyle(Palette.paperRule)
                            Text(section.text)
                                .font(TFont.serif(wide ? 25 : 20))
                                .foregroundStyle(Palette.paperInk)
                                .lineSpacing(6)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text(letter.signOff)
                        .font(TFont.chapter(wide ? 28 : 22))
                        .foregroundStyle(Palette.paperInk)
                        .padding(.top, 8)
                }
                .padding(wide ? 56 : 28)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PaperBackground())
                .padding(.horizontal, wide ? 60 : 16)
                .padding(.vertical, 10)
                .scaleEffect(y: unfolded ? 1 : 0.2, anchor: .top)
                .opacity(unfolded ? 1 : 0)
            }
            .frame(maxWidth: 900)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { letterButtons(l, letter) }
                VStack(spacing: 10) { letterButtons(l, letter) }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder private func letterButtons(_ l: Language, _ letter: BookEngine.Letter) -> some View {
        GlassButton(title: reading ? l.pick("Stop reading", "Stopio darllen") : l.pick("Read it to me", "Darllenwch e i mi"),
                    symbol: reading ? "stop.fill" : "speaker.wave.2.fill") {
            if reading {
                reading = false
                model.voice.stop()
            } else {
                reading = true
                Task {
                    await model.voice.say(letter.greeting)
                    for s in letter.sections where reading { await model.voice.say(s.text) }
                    if reading { await model.voice.say(letter.signOff.replacingOccurrences(of: "\n", with: " ")) }
                    reading = false
                }
            }
        }
        GlassButton(title: l.pick("Choose who it's for", "Dewis i bwy"), symbol: "person.crop.circle") { choosing = true }
        if let url = exportURL {
            ShareLink(item: url) {
                Label(l.pick("Share the letter", "Rhannu'r llythyr"), systemImage: "square.and.arrow.up")
                    .font(TFont.body(20, bold: true))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 22)
                    .frame(minHeight: Metrics.target)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
            }
        } else {
            GlassButton(title: l.pick("Make a copy to keep", "Gwneud copi i'w gadw"), symbol: "doc.richtext") {
                exportURL = BookEngine.makeLetter(model.journal)
            }
        }
        if model.journal.lighthouseLit {
            GlassButton(title: l.pick("The Voyage Home", "Y Daith Adref"), symbol: "sailboat.fill", prominent: true) { model.startVoyageHome() }
        }
    }
}

/// Wraps buttons onto as many rows as they need.
struct FlowRow<Item: Hashable, Content: View>: View {
    var items: [Item]
    @ViewBuilder var content: (Item) -> Content

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(items, id: \.self) { content($0) }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 800
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(width, widest), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var rows: [[(LayoutSubview, CGSize)]] = [[]]
        var x: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > bounds.width { rows.append([]); x = 0 }
            rows[rows.count - 1].append((s, size))
            x += size.width + spacing
        }
        var y = bounds.minY
        for row in rows {
            let rowWidth = row.map { $0.1.width }.reduce(0, +) + spacing * CGFloat(max(0, row.count - 1))
            var cx = bounds.minX + (bounds.width - rowWidth) / 2
            let h = row.map { $0.1.height }.max() ?? 0
            for (s, size) in row {
                s.place(at: CGPoint(x: cx, y: y), proposal: ProposedViewSize(size))
                cx += size.width + spacing
            }
            y += h + spacing
        }
    }
}
