import SwiftUI
import Combine

struct TideSummary: Equatable {
    var island: IslandID
    var storyCount: Int
    var keepsakes: [Keepsake]
    var becameGlowing: Bool
    var lighthouseOpened: Bool
    var lighthouseLit: Bool
}

@MainActor
final class AppModel: ObservableObject {
    enum Screen: Equatable {
        case welcome
        case arrival
        case chart
        case sailing(IslandID)
        case tide
        case lanternLit
        case readback(IslandID)
        case letter
        case voyageHome
    }

    enum Sheet: String, Identifiable {
        case keepsakes, crew, book, family, support
        var id: String { rawValue }
    }

    @Published var journal: LifeJournal {
        didSet { scheduleSave(); applySettings() }
    }
    @Published var screen: Screen
    @Published var sheet: Sheet?
    @Published private(set) var tide: TideSession?
    @Published private(set) var lastTide: TideSummary?
    @Published var chartHint: String?
    @Published var consentPaused = false

    let world: WorldScene
    let voice: Voice
    let listener: Listener
    let sounds: SoundBoard

    private var saveTask: Task<Void, Never>?
    private var greetedThisLaunch = false
    private var relays = Set<AnyCancellable>()

    var language: Language { journal.language }

    init() {
        world = WorldScene()
        voice = Voice()
        listener = Listener()
        sounds = SoundBoard()
        let loaded = JournalStore.load()
        journal = loaded ?? LifeJournal()
        screen = (loaded?.isSetUp ?? false) ? .arrival : .welcome
        applySettings()
        voice.onSpeakingChanged = { [weak self] speaking in self?.sounds.duck(speaking) }
        voice.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &relays)
        listener.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &relays)
        refreshWorld(animated: false)
        if journal.pendingBottle != nil && screen == .arrival { world.showBottle(true) }
    }

    // MARK: Saving

    private func scheduleSave() {
        saveTask?.cancel()
        let snapshot = journal
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            JournalStore.save(snapshot)
        }
    }

    func saveNow() { JournalStore.save(journal) }

    private func applySettings() {
        voice.speed = journal.settings.speechSpeed
        voice.language = journal.language
        listener.pause = journal.settings.listeningPause
        sounds.seaEnabled = journal.settings.seaSounds
    }

    // MARK: World

    func refreshWorld(animated: Bool) {
        let lanterns = Dictionary(uniqueKeysWithValues: IslandID.allCases.map { ($0, journal.lanterns(on: $0)) })
        let glowing = Set(IslandID.allCases.filter { journal.isGlowing($0) })
        let lighthouse: Props.LighthouseState = journal.lighthouseLit ? .lit : (journal.lighthouseOpen ? .open : .resting)
        world.refresh(lanterns: lanterns, glowing: glowing, lighthouse: lighthouse, animated: animated) { [weak self] _ in
            self?.sounds.play(.lantern, volume: 0.6)
        }
    }

    func handle(_ hit: WorldScene.Hit) {
        switch (screen, hit) {
        case (.arrival, .bottle): openBottle()
        case (.arrival, .island): openChart()
        case (.chart, .island(let id)): choose(id)
        default: break
        }
    }

    // MARK: Setting up

    func completeSetup(name: String, place: String, contact: String, language: Language) {
        journal.storytellerName = name.trimmed
        journal.place = place.trimmed
        journal.familyContact = contact.trimmed
        journal.language = language
        journal.consentGiven = Date()
        journal.lastWeeklyConsent = Date()
        saveNow()
        withAnimation(.easeInOut(duration: 1.2)) { screen = .arrival }
    }

    func loadSampleVoyage() {
        voice.stop()
        world.resetLanterns()
        journal = SampleLife.make(language: journal.language)
        saveNow()
        refreshWorld(animated: false)
        world.showBottle(journal.pendingBottle != nil)
        greetedThisLaunch = false
        withAnimation(.easeInOut(duration: 1.2)) { screen = .arrival }
        world.go(to: .shore, duration: 2)
    }

    func eraseEverything() {
        voice.stop()
        listener.cancel()
        JournalStore.eraseEverything()
        world.resetLanterns()
        world.showBottle(false)
        journal = LifeJournal()
        sheet = nil
        greetedThisLaunch = false
        withAnimation { screen = .welcome }
        world.go(to: .shore, duration: 2)
    }

    // MARK: Arrival

    func arrive() {
        world.go(to: .shore, duration: 3.2)
        world.highlight(nil)
        sounds.startSea()
        if journal.pendingBottle != nil { world.showBottle(true) }
        guard !greetedThisLaunch else { return }
        greetedThisLaunch = true
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            await voice.say(greeting)
            if journal.needsWeeklyConsent { return }
            if let bottle = journal.pendingBottle {
                await voice.say(language.pick("A message in a bottle has washed ashore, from \(bottle.from).",
                                              "Mae neges mewn potel wedi golchi i'r lan, gan \(bottle.from)."))
            } else {
                await voice.say(arrivalQuestion)
            }
        }
    }

    var greeting: String {
        let name = journal.firstName
        let day = DateFormatter.tideline("EEEE", language)
        switch language {
        case .english:
            let place = journal.place.trimmed.isEmpty ? "" : ", and we're in \(journal.place)"
            return "\(Orientation.salutation(language)), \(name). It's \(day)\(place)."
        case .welsh:
            return "\(Orientation.salutation(language)), \(name). \(day) yw hi heddiw."
        }
    }

    var arrivalQuestion: String {
        journal.stories.isEmpty
            ? language.pick("Shall we set sail and start at the harbour?", "Gawn ni hwylio, a dechrau yn yr harbwr?")
            : language.pick("Shall we set sail today?", "Gawn ni hwylio heddiw?")
    }

    func confirmWeeklyConsent(_ yes: Bool) {
        if yes {
            journal.lastWeeklyConsent = Date()
            consentPaused = false
            Task { await voice.say(arrivalQuestion) }
        } else {
            consentPaused = true
        }
    }

    // MARK: The chart

    func openChart() {
        guard !journal.needsWeeklyConsent, !consentPaused else { return }
        voice.stop()
        chartHint = nil
        withAnimation(.easeInOut(duration: 1.0)) { screen = .chart }
        world.showBottle(false)
        world.go(to: .chart, duration: 3.4)
        world.highlight(journal.suggestedIsland)
        sounds.play(.tap, volume: 0.4)
    }

    func choose(_ id: IslandID) {
        if id == .lighthouse && !journal.lighthouseOpen {
            let left = IslandID.islandsToOpenLighthouse - journal.glowingIslandCount
            chartHint = language.pick(
                "The lighthouse opens once four islands glow. \(left == 1 ? "One more to go." : "\(left) more to go.")",
                "Bydd y goleudy'n agor pan fydd pedair ynys yn disgleirio.")
            Task { await voice.say(chartHint ?? "") }
            return
        }
        if id == .lighthouse && journal.lighthouseLit {
            voice.stop()
            withAnimation { screen = .letter }
            world.go(to: .island(.lighthouse), duration: 3)
            return
        }
        sail(to: id, bottle: nil)
    }

    /// "Let's go to the Pier" — the storyteller can choose a shore by voice.
    func chooseByVoice() {
        Task {
            await voice.say(language.pick("Where shall we sail?", "I ble awn ni?"))
            guard await listener.ensurePermission() else { return }
            let heard = await listener.listen(language: language, keepRecording: false).text.lowercased()
            guard !heard.isEmpty else { return }
            if heard.contains("voyage home") || heard.contains("taith adref"), journal.lighthouseLit {
                startVoyageHome()
                return
            }
            if let match = IslandID.allCases.first(where: { id in id.spokenAliases.contains { heard.contains($0) } }) {
                choose(match)
            } else {
                let s = journal.suggestedIsland
                await voice.say(language.pick("Shall we try \(s.name(language))? Touch it when you're ready.",
                                              "Beth am \(s.name(language))? Cyffyrddwch â hi pan fyddwch chi'n barod."))
            }
        }
    }

    func sail(to id: IslandID, bottle: Bottle?) {
        voice.stop()
        chartHint = nil
        world.highlight(nil)
        withAnimation(.easeInOut(duration: 0.9)) { screen = .sailing(id) }
        Task {
            async let boat: Void = world.voyage(to: id)
            async let camera: Void = world.glide(to: .island(id), duration: 4.6)
            _ = await (boat, camera)
            startTide(on: id, bottle: bottle)
        }
    }

    // MARK: Messages in a bottle

    func openBottle() {
        guard var bottle = journal.pendingBottle else { return }
        sounds.play(.bottle)
        bottle.opened = Date()
        if let i = journal.bottles.firstIndex(where: { $0.id == bottle.id }) { journal.bottles[i] = bottle }
        world.showBottle(false)
        world.go(to: .chart, duration: 2.5)
        sail(to: bottle.island, bottle: bottle)
    }

    func send(bottle: Bottle) {
        journal.bottles.append(bottle)
    }

    // MARK: Tides

    var guide: Guide {
        if journal.settings.useClaude, let key = Keychain.load(), !key.isEmpty { return ClaudeGuide(apiKey: key) }
        return GentleGuide()
    }

    func startTide(on id: IslandID, bottle: Bottle?) {
        let session = TideSession(model: self, island: id, bottle: bottle, guide: guide)
        tide = session
        withAnimation(.easeInOut(duration: 1.0)) { screen = .tide }
        session.begin()
    }

    func upsert(_ story: Story) {
        if let i = journal.stories.firstIndex(where: { $0.id == story.id }) {
            journal.stories[i] = story
        } else {
            journal.stories.append(story)
        }
        if let bottleID = story.bottleID, let i = journal.bottles.firstIndex(where: { $0.id == bottleID }) {
            journal.bottles[i].storyID = story.id
        }
    }

    func addKeepsake(_ c: KeepsakeCandidate, island: IslandID, storyID: UUID) -> (Keepsake, Bool) {
        let result = journal.addKeepsake(name: c.name, kind: c.kind, sentence: c.sentence, island: island, storyID: storyID)
        return (result.0, result.isNew)
    }

    func noteDistress() { journal.distressLog.append(Date()) }
    func noteDisclosure() { journal.disclosureLog.append(Date()) }

    func finishTide(_ session: TideSession) {
        let island = session.island
        let told = session.storyIDs.filter { id in journal.stories.contains { $0.id == id && !$0.answers.isEmpty } }
        let summary = TideSummary(
            island: island,
            storyCount: told.count,
            keepsakes: session.keepsakes,
            becameGlowing: journal.isGlowing(island) && !session.glowingAtStart.contains(island),
            lighthouseOpened: journal.lighthouseOpen && !session.lighthouseOpenAtStart,
            lighthouseLit: island == .lighthouse && journal.lighthouseLit && !session.glowingAtStart.contains(.lighthouse))
        lastTide = summary
        tide = nil
        voice.clearCaption()
        saveNow()
        guard summary.storyCount > 0 else {
            backToChart()
            return
        }
        withAnimation(.easeInOut(duration: 1.0)) { screen = .lanternLit }
        Task {
            await world.glide(to: .lantern(island), duration: 2.6)
            refreshWorld(animated: true)
        }
    }

    func backToChart() {
        voice.stop()
        withAnimation(.easeInOut(duration: 1.0)) { screen = .chart }
        world.go(to: .chart, duration: 3.2)
        world.highlight(journal.suggestedIsland)
        Task { await world.voyage(to: nil) }
    }

    func backToShore() {
        voice.stop()
        withAnimation(.easeInOut(duration: 1.0)) { screen = .arrival }
        world.highlight(nil)
        Task { await world.voyage(to: nil) }
        arrive()
    }

    func readBack(_ island: IslandID) {
        voice.stop()
        withAnimation(.easeInOut(duration: 0.9)) { screen = .readback(island) }
        world.go(to: .island(island), duration: 2.5)
    }

    func openLetter() {
        voice.stop()
        withAnimation(.easeInOut(duration: 0.9)) { screen = .letter }
        world.go(to: .island(.lighthouse), duration: 2.5)
    }

    func startVoyageHome() {
        voice.stop()
        sheet = nil
        world.highlight(nil)
        withAnimation(.easeInOut(duration: 1.2)) { screen = .voyageHome }
    }

    // MARK: Family

    func setCrewPhoto(_ data: Data, for keepsake: Keepsake) {
        let name = "\(keepsake.id.uuidString).jpg"
        let image = UIImage(data: data)
        let jpeg = image?.jpegData(compressionQuality: 0.85) ?? data
        try? jpeg.write(to: JournalStore.photoURL(name), options: [.atomic, .completeFileProtection])
        journal.crewPhotos[keepsake.key] = name
    }

    func crewPhoto(for keepsake: Keepsake) -> UIImage? {
        guard let name = journal.crewPhotos[keepsake.key] else { return nil }
        return UIImage(contentsOfFile: JournalStore.photoURL(name).path)
    }
}

extension DateFormatter {
    static func tideline(_ format: String, _ language: Language, date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = language.dateLocale
        f.setLocalizedDateFormatFromTemplate(format)
        if format == "EEEE" { f.dateFormat = "EEEE" }
        return f.string(from: date)
    }
}

enum Orientation {
    enum PartOfDay { case morning, afternoon, evening, night }

    static func partOfDay(_ date: Date = Date()) -> PartOfDay {
        let h = Calendar.current.component(.hour, from: date)
        switch h {
        case 5..<12: return .morning
        case 12..<17: return .afternoon
        case 17..<22: return .evening
        default: return .night
        }
    }

    static func partName(_ l: Language, _ date: Date = Date()) -> String {
        switch partOfDay(date) {
        case .morning: return l.pick("morning", "bore")
        case .afternoon: return l.pick("afternoon", "prynhawn")
        case .evening: return l.pick("evening", "noswaith")
        case .night: return l.pick("night", "nos")
        }
    }

    static func salutation(_ l: Language, _ date: Date = Date()) -> String {
        switch partOfDay(date) {
        case .morning: return l.pick("Good morning", "Bore da")
        case .afternoon: return l.pick("Good afternoon", "Prynhawn da")
        case .evening: return l.pick("Good evening", "Noswaith dda")
        case .night: return l.pick("Good evening", "Nos da")
        }
    }
}
