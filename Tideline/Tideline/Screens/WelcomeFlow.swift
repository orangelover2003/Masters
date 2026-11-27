import SwiftUI

/// A five-minute setup, then the storyteller can use Tideline alone.
struct WelcomeFlow: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass

    enum Step: Int { case hello, who, family, consent, voice }
    @State private var step: Step = .hello
    @State private var name = ""
    @State private var place = ""
    @State private var contact = ""
    @State private var language: Language = .english
    @State private var titleShown = false
    @State private var notToday = false
    @FocusState private var focused: Bool

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.abyss.opacity(0.55), .clear, Palette.abyss.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            SparkleField().ignoresSafeArea().opacity(0.6)

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    languageToggle
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 16)
                Spacer(minLength: 20)
                Group {
                    switch step {
                    case .hello: hello
                    case .who: who
                    case .family: family
                    case .consent: consent
                    case .voice: voiceStep
                    }
                }
                .frame(maxWidth: 680)
                .padding(.horizontal, Metrics.gutter)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 30)), removal: .opacity.combined(with: .offset(y: -20))))
                .id(step)
                Spacer(minLength: 30)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: step)
        .onAppear {
            language = model.journal.language
            model.world.go(to: .shore, duration: 0.1)
            model.sounds.startSea()
            withAnimation(.easeOut(duration: 2.4).delay(0.4)) { titleShown = true }
        }
    }

    private var l: Language { language }

    private var languageToggle: some View {
        HStack(spacing: 0) {
            ForEach(Language.allCases) { option in
                Button {
                    language = option
                    model.journal.language = option
                } label: {
                    Text(option.nativeName)
                        .font(TFont.body(18, bold: language == option))
                        .foregroundStyle(language == option ? Palette.abyss : Palette.ink)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 56)
                        .background(Capsule().fill(language == option ? Palette.gold : .clear))
                }
                .buttonStyle(SoftPressStyle())
            }
        }
        .padding(4)
        .background(Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, .dark))
        .accessibilityLabel("Language")
    }

    // MARK: Steps

    private var hello: some View {
        VStack(spacing: wide ? 26 : 18) {
            Text("Tideline")
                .font(TFont.chapter(wide ? 96 : 64))
                .foregroundStyle(LinearGradient(colors: [Palette.ink, Palette.gold], startPoint: .top, endPoint: .bottom))
                .shadow(color: Palette.gold.opacity(0.35), radius: 30)
                .opacity(titleShown ? 1 : 0)
                .scaleEffect(titleShown ? 1 : 0.94)
            Text(l.pick("Your life, told as a voyage.", "Eich bywyd, wedi'i adrodd fel mordaith."))
                .font(TFont.serif(wide ? 30 : 23))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Text(l.pick("Each chapter is an island. Each story lights a lantern. Your family keeps the book.",
                        "Mae pob pennod yn ynys. Mae pob stori'n goleuo llusern. Mae'ch teulu'n cadw'r llyfr."))
                .font(TFont.body(wide ? 21 : 18))
                .foregroundStyle(Palette.mist)
                .multilineTextAlignment(.center)
                .padding(.bottom, 10)
            GlassButton(title: l.pick("Begin setting up", "Dechrau gosod"), symbol: "sailboat.fill", prominent: true) { step = .who }
            GlassButton(title: l.pick("Try a sample voyage", "Rhoi cynnig ar fordaith enghreifftiol"), symbol: "sparkles") { model.loadSampleVoyage() }
            Text(l.pick("Setting up takes about five minutes. Family can help.", "Mae'n cymryd tua phum munud. Gall y teulu helpu."))
                .font(TFont.body(16))
                .foregroundStyle(Palette.faint)
        }
    }

    private var who: some View {
        card {
            stepTitle(l.pick("Who will be telling their stories?", "Pwy fydd yn adrodd eu straeon?"))
            field(l.pick("Their name", "Eu henw"), text: $name, prompt: "Glenys Morgan")
            field(l.pick("Where they are now", "Ble maen nhw nawr"), text: $place, prompt: l.pick("Cardiff", "Caerdydd"))
            Text(l.pick("The place is shown on every screen, alongside the day and time.", "Mae'r lle'n cael ei ddangos ar bob sgrin, gyda'r diwrnod a'r amser."))
                .font(TFont.body(17)).foregroundStyle(Palette.mist)
            nav(next: name.trimmed.isEmpty ? nil : { step = .family }, back: { step = .hello })
        }
    }

    private var family: some View {
        card {
            stepTitle(l.pick("Who should Tideline keep close?", "Pwy ddylai Tideline ei gadw'n agos?"))
            field(l.pick("A family contact (optional)", "Aelod o'r teulu (dewisol)"), text: $contact, prompt: "Sian")
            Text(l.pick("They can send questions as messages in a bottle, read and listen to the stories, and will be told gently if Tideline notices a hard week. Billing is only ever through the family, never the storyteller.",
                        "Gallan nhw anfon cwestiynau fel negeseuon mewn potel, darllen a gwrando ar y straeon, a chael gwybod yn dyner os yw Tideline yn sylwi ar wythnos anodd."))
                .font(TFont.body(18)).foregroundStyle(Palette.mist)
            nav(next: { step = .consent }, back: { step = .who })
        }
    }

    private var consent: some View {
        let first = name.split(separator: " ").first.map(String.init) ?? name
        let lines = consentLines(first)
        return card {
            stepTitle(l.pick("Hello, \(first).", "Helo, \(first)."))
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "light.beacon.max.fill").foregroundStyle(Palette.gold).font(.system(size: 20)).padding(.top, 3)
                    Text(line).font(TFont.body(wide ? 24 : 20)).foregroundStyle(Palette.ink)
                }
            }
            if notToday {
                Text(l.pick("That's alright. Nothing has been kept. You can come back whenever you like.",
                            "Mae hynny'n iawn. Does dim wedi'i gadw. Gallwch ddod yn ôl unrhyw bryd."))
                    .font(TFont.body(19)).foregroundStyle(Palette.seafoam)
            }
            VStack(spacing: 12) {
                GlassButton(title: l.pick("Yes, I'm happy to begin", "Ydw, rwy'n hapus i ddechrau"), symbol: "checkmark", prominent: true) { step = .voice }
                HStack(spacing: 12) {
                    GlassButton(title: l.pick("Read this to me", "Darllenwch hwn i mi"), symbol: "speaker.wave.2.fill") {
                        Task { for line in lines { await model.voice.say(line, language: l) } }
                    }
                    GlassButton(title: l.pick("Not today", "Dim heddiw"), symbol: "moon.zzz.fill") { notToday = true }
                }
            }
            .padding(.top, 6)
        }
    }

    private func consentLines(_ first: String) -> [String] {
        [l.pick("Tideline would like to listen to the stories of your life, and keep them safe in a book for your family.",
                "Hoffai Tideline wrando ar straeon eich bywyd, a'u cadw'n ddiogel mewn llyfr i'ch teulu."),
         l.pick("You choose what your family sees. Any story can be just for you.",
                "Chi sy'n dewis beth mae'ch teulu'n ei weld. Gall unrhyw stori fod i chi'n unig."),
         l.pick("You can stop at any time, and nothing is ever a test.",
                "Gallwch stopio unrhyw bryd, a does dim byd yn brawf."),
         l.pick("Tideline never asks about money, bank accounts or passwords.",
                "Dydy Tideline byth yn gofyn am arian, cyfrifon banc na chyfrineiriau.")]
    }

    private var voiceStep: some View {
        card {
            stepTitle(l.pick("Tideline listens when the light turns seafoam.", "Mae Tideline yn gwrando pan fydd y golau'n troi'n wyrddlas."))
            HStack {
                Spacer()
                OrbView(mood: model.listener.permission == .granted ? .listening : .resting, size: wide ? 150 : 120, energy: { 0.3 }, action: {}, label: "")
                    .allowsHitTesting(false)
                Spacer()
            }
            Text(l.pick("Speak whenever you're ready, and take your time. Tideline waits for a long, comfortable pause before it replies. Typing is always there too.",
                        "Siaradwch pan fyddwch chi'n barod, a chymerwch eich amser. Mae Tideline yn aros am saib hir cyn ateb. Gallwch deipio hefyd."))
                .font(TFont.body(19)).foregroundStyle(Palette.mist)
            if model.listener.permission == .denied {
                Text(l.pick("Listening is turned off. That's alright: you can type your stories instead, or turn it on later in Settings.",
                            "Mae gwrando wedi'i ddiffodd. Mae hynny'n iawn: gallwch deipio eich straeon yn lle hynny."))
                    .font(TFont.body(18)).foregroundStyle(Palette.seafoam)
            }
            VStack(spacing: 12) {
                if model.listener.permission != .granted {
                    GlassButton(title: l.pick("Turn on listening", "Troi gwrando ymlaen"), symbol: "mic.fill", prominent: true) {
                        Task { await model.listener.ensurePermission() }
                    }
                }
                GlassButton(title: l.pick("Set sail", "Hwylio"), symbol: "sailboat.fill", prominent: model.listener.permission == .granted) {
                    model.completeSetup(name: name, place: place, contact: contact, language: language)
                }
            }
        }
    }

    // MARK: Pieces

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 20) { content() }
            .padding(wide ? 40 : 26)
            .background(GlassBackground(corner: 34))
    }

    private func stepTitle(_ text: String) -> some View {
        Text(text)
            .font(TFont.chapter(wide ? 40 : 30))
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func field(_ label: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(TFont.body(18, bold: true)).foregroundStyle(Palette.mist)
            TextField("", text: text, prompt: Text(prompt).foregroundColor(Palette.faint))
                .font(TFont.body(wide ? 28 : 24))
                .foregroundStyle(Palette.ink)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .focused($focused)
                .padding(.horizontal, 18)
                .frame(minHeight: 64)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.white.opacity(0.18)))
        }
    }

    private func nav(next: (() -> Void)?, back: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            GlassButton(title: l.pick("Back", "Yn ôl"), symbol: "chevron.left") { focused = false; back() }
            Spacer()
            if let next {
                GlassButton(title: l.pick("Continue", "Ymlaen"), symbol: "chevron.right", prominent: true) { focused = false; next() }
            }
        }
        .padding(.top, 6)
    }
}
