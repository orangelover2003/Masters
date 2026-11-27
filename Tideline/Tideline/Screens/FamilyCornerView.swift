import SwiftUI

/// For family: send messages in a bottle, read and listen, make the book, and look after settings.
/// No purchases are ever shown to the storyteller; any billing belongs to the family account.
struct FamilyCornerView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var from = ""
    @State private var question = ""
    @State private var island: IslandID = .harbour
    @State private var sentNote: String?
    @State private var bookURL: URL?
    @State private var aboutURL: URL?
    @State private var apiKey = ""
    @State private var keySaved = false
    @State private var confirmErase = false
    @State private var confirmSample = false

    var body: some View {
        let l = model.language
        SheetScaffold(title: l.pick("For family", "I'r teulu"),
                      subtitle: l.pick("Everything \(model.journal.firstName.isEmpty ? "your storyteller" : model.journal.firstName) does in Tideline is free. This corner is for the people who love them.",
                                       "Mae popeth mae \(model.journal.firstName) yn ei wneud yn Tideline am ddim. Mae'r gornel hon i'r bobl sy'n eu caru.")) {
            notes(l)
            bottleComposer(l)
            sentBottles(l)
            keepsakesAndBook(l)
            settings(l)
            conversation(l)
            trying(l)
            section(l.pick("Help", "Cymorth"), symbol: "heart.fill") {
                GlassButton(title: l.pick("Support lines", "Llinellau cymorth"), symbol: "phone.fill") { model.sheet = .support }
            }
        }
        .onAppear {
            if from.isEmpty { from = model.journal.familyContact }
            island = model.journal.suggestedIsland == .lighthouse ? .hearthCove : model.journal.suggestedIsland
        }
        .alert(l.pick("Erase everything?", "Dileu popeth?"), isPresented: $confirmErase) {
            Button(l.pick("Erase every story, recording and photo", "Dileu pob stori, recordiad a llun"), role: .destructive) { model.eraseEverything() }
            Button(l.pick("Keep everything", "Cadw popeth"), role: .cancel) {}
        } message: {
            Text(l.pick("This can't be undone. Make the book first if you'd like to keep a copy.", "Does dim modd dadwneud hyn."))
        }
        .alert(l.pick("Replace with the sample voyage?", "Rhoi'r fordaith enghreifftiol yn ei lle?"), isPresented: $confirmSample) {
            Button(l.pick("Load the sample voyage", "Llwytho'r fordaith enghreifftiol"), role: .destructive) {
                model.sheet = nil
                model.loadSampleVoyage()
            }
            Button(l.pick("Cancel", "Canslo"), role: .cancel) {}
        } message: {
            Text(l.pick("The stories on this device will be replaced by Glenys's sample voyage.", "Bydd y straeon ar y ddyfais hon yn cael eu disodli."))
        }
    }

    // MARK: Sections

    private func section<Content: View>(_ title: String, symbol: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: symbol)
                .font(TFont.body(24, bold: true))
                .foregroundStyle(Palette.gold)
            content()
        }
        .padding(sizeClass == .regular ? 28 : 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassBackground(corner: 28))
    }

    @ViewBuilder private func notes(_ l: Language) -> some View {
        let recentHarm = model.journal.disclosureLog.contains { $0 > Date().addingTimeInterval(-14 * 24 * 3600) }
        if model.journal.distressPatternThisWeek || recentHarm {
            section(l.pick("A gentle note", "Nodyn tyner"), symbol: "hand.raised.fill") {
                if model.journal.distressPatternThisWeek {
                    Text(l.pick("Tideline noticed a few sad or unsettled moments this week. It didn't probe; it offered comfort and a rest. It might be a good week for a visit or a call.",
                                "Sylwodd Tideline ar ychydig o eiliadau trist yr wythnos hon. Efallai ei bod yn wythnos dda am ymweliad neu alwad."))
                        .font(TFont.body(19)).foregroundStyle(Palette.ink)
                }
                if recentHarm {
                    Text(l.pick("In a recent tide, something was said that sounded like they may not feel safe. Please check in with them today. In a care home, the safeguarding lead should be told.",
                                "Mewn sgwrs ddiweddar, dywedwyd rhywbeth a oedd yn swnio fel nad ydyn nhw'n teimlo'n ddiogel. Cysylltwch â nhw heddiw os gwelwch yn dda."))
                        .font(TFont.body(19, bold: true)).foregroundStyle(Palette.ember)
                }
            }
        }
    }

    private func bottleComposer(_ l: Language) -> some View {
        section(l.pick("Send a message in a bottle", "Anfon neges mewn potel"), symbol: "envelope.fill") {
            Text(l.pick("Ask one gentle question. It will wash ashore at their next tide. Keep it short, concrete and sensory, and never a test.",
                        "Gofynnwch un cwestiwn tyner. Bydd yn golchi i'r lan yn y sgwrs nesaf."))
                .font(TFont.body(18)).foregroundStyle(Palette.mist)
            inputField(l.pick("From", "Oddi wrth"), text: $from, prompt: "Sian")
            inputField(l.pick("Your question", "Eich cwestiwn"), text: $question, prompt: l.pick("Mam, what was your wedding day like?", "Mam, sut ddiwrnod oedd diwrnod eich priodas?"))
            if question.wordCount > 18 {
                Text(l.pick("A little shorter is kinder: 18 words or fewer.", "Mae ychydig yn fyrrach yn fwy caredig: 18 gair neu lai."))
                    .font(TFont.body(16)).foregroundStyle(Palette.ember)
            }
            Text(l.pick("Which island does it belong to?", "I ba ynys mae'n perthyn?"))
                .font(TFont.body(18, bold: true)).foregroundStyle(Palette.mist)
            FlowLayout(spacing: 10) {
                ForEach(IslandID.moments) { id in
                    Button { island = id } label: {
                        Text(id.name(l))
                            .font(TFont.body(17, bold: island == id))
                            .foregroundStyle(island == id ? Palette.abyss : Palette.ink)
                            .padding(.horizontal, 16).frame(minHeight: 56)
                            .background(Capsule().fill(island == id ? Palette.seafoam : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(SoftPressStyle())
                }
            }
            HStack {
                GlassButton(title: l.pick("Send the bottle", "Anfon y botel"), symbol: "paperplane.fill", prominent: true) {
                    let bottle = Bottle(from: from.trimmed.isEmpty ? l.pick("Family", "Teulu") : from.trimmed, question: question.trimmed, island: island)
                    model.send(bottle: bottle)
                    sentNote = l.pick("Sent. It will wash ashore at the next tide.", "Wedi'i hanfon. Bydd yn golchi i'r lan yn y sgwrs nesaf.")
                    question = ""
                }
                .disabled(question.trimmed.isEmpty)
                .opacity(question.trimmed.isEmpty ? 0.5 : 1)
                if let sentNote {
                    Text(sentNote).font(TFont.body(18)).foregroundStyle(Palette.seafoam)
                }
            }
        }
    }

    @ViewBuilder private func sentBottles(_ l: Language) -> some View {
        let bottles = model.journal.bottles.sorted { $0.sent > $1.sent }
        if !bottles.isEmpty {
            section(l.pick("Bottles sent", "Poteli wedi'u hanfon"), symbol: "tray.full.fill") {
                ForEach(bottles) { b in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("“\(b.question)”").font(TFont.serif(21)).foregroundStyle(Palette.ink)
                        Text(status(of: b, l)).font(TFont.body(16)).foregroundStyle(b.storyID != nil ? Palette.seafoam : Palette.mist)
                        if let id = b.storyID, let story = model.journal.stories.first(where: { $0.id == id }), !story.justForMe {
                            ForEach(story.answers, id: \.self) { a in
                                Text(a).font(TFont.italic(18)).foregroundStyle(Palette.mist)
                            }
                        }
                    }
                    Divider().overlay(Color.white.opacity(0.1))
                }
            }
        }
    }

    private func status(of b: Bottle, _ l: Language) -> String {
        if b.storyID != nil { return l.pick("From \(b.from) · Answered", "Gan \(b.from) · Wedi'i ateb") }
        if b.opened != nil { return l.pick("From \(b.from) · Opened", "Gan \(b.from) · Wedi'i agor") }
        return l.pick("From \(b.from) · Waiting for the next tide", "Gan \(b.from) · Yn aros am y sgwrs nesaf")
    }

    private func keepsakesAndBook(_ l: Language) -> some View {
        section(l.pick("The book", "Y llyfr"), symbol: "book.closed.fill") {
            Text(l.pick("\(model.journal.sharedStories.count) stories shared · \(model.journal.keepsakes.count) keepsakes · \(model.journal.glowingIslandCount) islands glowing",
                        "\(model.journal.sharedStories.count) stori · \(model.journal.keepsakes.count) trysor · \(model.journal.glowingIslandCount) ynys yn disgleirio"))
                .font(TFont.body(18)).foregroundStyle(Palette.mist)
            FlowLayout(spacing: 12) {
                GlassButton(title: l.pick("Read the book", "Darllen y llyfr"), symbol: "book.fill") { model.sheet = .book }
                exportButton(url: bookURL, make: { bookURL = BookEngine.makeBook(model.journal) },
                             makeTitle: l.pick("Make the book PDF", "Gwneud PDF o'r llyfr"), shareTitle: l.pick("Share the book", "Rhannu'r llyfr"))
                exportButton(url: aboutURL, make: { aboutURL = BookEngine.makeAboutMe(model.journal) },
                             makeTitle: l.pick("“About me” page for carers", "Tudalen “Amdana i” i ofalwyr"), shareTitle: l.pick("Share “About me”", "Rhannu “Amdana i”"))
                if model.journal.lighthouseLit {
                    GlassButton(title: l.pick("The Letter Forward", "Y Llythyr Ymlaen"), symbol: "envelope.open.fill") {
                        model.sheet = nil
                        model.openLetter()
                    }
                    GlassButton(title: l.pick("The Voyage Home", "Y Daith Adref"), symbol: "sailboat.fill") { model.startVoyageHome() }
                }
            }
        }
    }

    @ViewBuilder private func exportButton(url: URL?, make: @escaping () -> Void, makeTitle: String, shareTitle: String) -> some View {
        if let url {
            ShareLink(item: url) {
                Label(shareTitle, systemImage: "square.and.arrow.up")
                    .font(TFont.body(19, bold: true)).foregroundStyle(Palette.abyss)
                    .padding(.horizontal, 22).frame(minHeight: Metrics.target)
                    .background(Capsule().fill(Palette.gold))
            }
        } else {
            GlassButton(title: makeTitle, symbol: "doc.richtext", action: make)
        }
    }

    private func settings(_ l: Language) -> some View {
        section(l.pick("Settings", "Gosodiadau"), symbol: "slider.horizontal.3") {
            inputField(l.pick("Storyteller's name", "Enw'r storïwr"), text: $model.journal.storytellerName, prompt: "")
            inputField(l.pick("Where they are", "Ble maen nhw"), text: $model.journal.place, prompt: "")
            inputField(l.pick("Family contact", "Cyswllt teulu"), text: $model.journal.familyContact, prompt: "")

            Text(l.pick("Language", "Iaith")).font(TFont.body(18, bold: true)).foregroundStyle(Palette.mist)
            HStack(spacing: 10) {
                ForEach(Language.allCases) { option in
                    Button { model.journal.language = option } label: {
                        Text(option.nativeName)
                            .font(TFont.body(18, bold: model.journal.language == option))
                            .foregroundStyle(model.journal.language == option ? Palette.abyss : Palette.ink)
                            .padding(.horizontal, 20).frame(minHeight: 56)
                            .background(Capsule().fill(model.journal.language == option ? Palette.gold : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(SoftPressStyle())
                }
            }

            slider(l.pick("Speaking pace", "Cyflymder siarad"), value: $model.journal.settings.speechSpeed, range: 0.75...1.25,
                   detail: l.pick("Slower", "Arafach"), detailEnd: l.pick("Quicker", "Cyflymach"))
            slider(l.pick("Quiet before Tideline replies", "Tawelwch cyn i Tideline ateb"), value: $model.journal.settings.listeningPause, range: 3...5,
                   detail: "3 s", detailEnd: "5 s")
            Toggle(l.pick("Sound of the sea", "Sŵn y môr"), isOn: $model.journal.settings.seaSounds)
                .font(TFont.body(20)).tint(Palette.seafoam).frame(minHeight: 56)
            Toggle(l.pick("Listen automatically after each question", "Gwrando'n awtomatig ar ôl pob cwestiwn"), isOn: $model.journal.settings.listenAutomatically)
                .font(TFont.body(20)).tint(Palette.seafoam).frame(minHeight: 56)
            GlassButton(title: l.pick("Hear the voice", "Clywed y llais"), symbol: "speaker.wave.2.fill") {
                Task { await model.voice.say(l.pick("This is how I'll sound. Is that a comfortable pace?", "Dyma sut y bydda i'n swnio. Ydy hwn yn gyflymder cyfforddus?")) }
            }
        }
    }

    private func conversation(_ l: Language) -> some View {
        section(l.pick("How Tideline talks", "Sut mae Tideline yn siarad"), symbol: "bubble.left.and.text.bubble.right.fill") {
            Text(l.pick("By default, conversations are guided on this device by Tideline's own gentle rules, and nothing leaves it. You can choose to let Claude guide the follow-up questions instead, using your own Anthropic API key. Answers are then sent to Anthropic to choose the next question. The safety rules always stay on the device.",
                        "Yn ddiofyn, mae sgyrsiau'n cael eu harwain ar y ddyfais hon, a does dim yn gadael. Gallwch ddewis gadael i Claude arwain y cwestiynau gan ddefnyddio eich allwedd API eich hun."))
                .font(TFont.body(18)).foregroundStyle(Palette.mist)
            Toggle(l.pick("Let Claude guide the conversation", "Gadael i Claude arwain y sgwrs"), isOn: $model.journal.settings.useClaude)
                .font(TFont.body(20)).tint(Palette.seafoam).frame(minHeight: 56)
            if model.journal.settings.useClaude {
                HStack(spacing: 12) {
                    SecureField("", text: $apiKey, prompt: Text(Keychain.load() == nil ? "sk-ant-…" : l.pick("Key saved", "Allwedd wedi'i chadw")).foregroundColor(Palette.faint))
                        .font(TFont.body(20)).foregroundStyle(Palette.ink)
                        .padding(.horizontal, 16).frame(minHeight: 60)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.08)))
                    GlassButton(title: l.pick("Save key", "Cadw"), symbol: "key.fill") {
                        Keychain.save(apiKey)
                        apiKey = ""
                        keySaved = true
                    }
                }
                if keySaved {
                    Text(l.pick("Saved in the Keychain on this device.", "Wedi'i chadw yn y Keychain ar y ddyfais hon."))
                        .font(TFont.body(16)).foregroundStyle(Palette.seafoam)
                }
            }
        }
    }

    private func trying(_ l: Language) -> some View {
        section(l.pick("Trying Tideline", "Rhoi cynnig ar Tideline"), symbol: "sparkles") {
            Text(l.pick("Load Glenys's sample voyage to see glowing islands, an open lighthouse and a waiting message, or erase everything on this device.",
                        "Llwythwch fordaith enghreifftiol Glenys, neu ddileu popeth ar y ddyfais hon."))
                .font(TFont.body(18)).foregroundStyle(Palette.mist)
            FlowLayout(spacing: 12) {
                GlassButton(title: l.pick("Load the sample voyage", "Llwytho'r fordaith enghreifftiol"), symbol: "sailboat.fill") { confirmSample = true }
                GlassButton(title: l.pick("Erase everything", "Dileu popeth"), symbol: "trash.fill") { confirmErase = true }
            }
        }
    }

    // MARK: Inputs

    private func inputField(_ label: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(TFont.body(18, bold: true)).foregroundStyle(Palette.mist)
            TextField("", text: text, prompt: Text(prompt).foregroundColor(Palette.faint), axis: .vertical)
                .font(TFont.body(21))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .frame(minHeight: 60)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.14)))
        }
    }

    private func slider(_ label: String, value: Binding<Double>, range: ClosedRange<Double>, detail: String, detailEnd: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(TFont.body(18, bold: true)).foregroundStyle(Palette.mist)
            HStack(spacing: 12) {
                Text(detail).font(TFont.body(16)).foregroundStyle(Palette.faint)
                Slider(value: value, in: range).tint(Palette.gold).frame(minHeight: 56)
                Text(detailEnd).font(TFont.body(16)).foregroundStyle(Palette.faint)
            }
        }
    }
}
