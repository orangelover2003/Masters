import Foundation

/// A tide: about ten minutes and three to five questions, with a natural ending.
@MainActor
final class TideSession: ObservableObject, Identifiable {
    enum Phase: Equatable { case arriving, speaking, listening, thinking, waiting, typing, offeringRest, ended }

    let id = UUID()
    let island: IslandID
    let bottle: Bottle?
    let glowingAtStart: Set<IslandID>
    let lighthouseOpenAtStart: Bool

    @Published private(set) var phase: Phase = .arriving
    @Published private(set) var question = ""
    @Published private(set) var reflection: String?
    @Published private(set) var keepsakes: [Keepsake] = []
    @Published var arrivingKeepsake: Keepsake?
    @Published private(set) var lastAnswer = ""
    @Published private(set) var language: Language

    private(set) var storyIDs: [UUID] = []
    private unowned let model: AppModel
    private let guide: Guide
    private var story: Story
    private var answersSinceRest = 0
    private var answersThisTide = 0
    private var unsureInARow = 0
    private var usedDetails = Set<String>()
    private var usedQuestions = Set<String>()
    private let started = Date()
    private var generation = 0
    private var keepsakeQueue: [Keepsake] = []
    private var showingKeepsakes = false
    private var loggedDistress = false

    init(model: AppModel, island: IslandID, bottle: Bottle?, guide: Guide) {
        self.model = model
        self.island = island
        self.bottle = bottle
        self.guide = guide
        self.language = model.journal.language
        glowingAtStart = Set(IslandID.allCases.filter { model.journal.isGlowing($0) })
        lighthouseOpenAtStart = model.journal.lighthouseOpen
        story = Story(island: island, bottleID: bottle?.id,
                      promptIndex: island == .lighthouse ? model.journal.nextLighthousePrompt : nil)
    }

    var isLighthouse: Bool { island == .lighthouse }

    func begin() {
        let g = generation
        Task { await open(generation: g) }
    }

    // MARK: Conversation

    private func context() -> GuideContext {
        GuideContext(island: island, language: language, storytellerName: model.journal.storytellerName,
                     familyContact: model.journal.familyContact, exchanges: story.exchanges,
                     answersThisTide: answersSinceRest, unsureInARow: unsureInARow,
                     usedDetails: usedDetails, usedQuestions: usedQuestions,
                     elapsed: Date().timeIntervalSince(started), journal: model.journal,
                     bottle: story.exchanges.isEmpty && storyIDs.isEmpty ? bottle : nil,
                     lighthousePrompt: story.promptIndex)
    }

    private func open(generation g: Int) async {
        let turn = await guide.opening(context())
        guard g == generation else { return }
        await deliver(turn, generation: g)
    }

    private func deliver(_ turn: GuideTurn, generation g: Int) async {
        if let l = turn.language { language = l }
        reflection = turn.reflection
        question = turn.question
        usedQuestions.insert(turn.question)
        if let d = turn.followedDetail { usedDetails.insert(d) }
        phase = .speaking
        if let r = turn.reflection {
            await model.voice.say(r, language: language)
            guard g == generation else { return }
        }
        await model.voice.say(turn.question, language: language)
        guard g == generation else { return }
        if turn.offerRest {
            phase = .offeringRest
            return
        }
        await listenIfWanted(generation: g)
    }

    private func listenIfWanted(generation g: Int) async {
        if model.journal.settings.listenAutomatically && model.listener.permission == .granted {
            await listen(generation: g)
        } else {
            phase = .waiting
        }
    }

    private func listen(generation g: Int) async {
        phase = .listening
        let heard = await model.listener.listen(language: language, keepRecording: true)
        guard g == generation else { return }
        if heard.text.trimmed.isEmpty {
            phase = .waiting
            return
        }
        await submit(heard.text, recording: heard.recording, uncertain: heard.uncertain, generation: g)
    }

    private func submit(_ text: String, recording: String?, uncertain: Bool, generation g: Int) async {
        lastAnswer = text
        phase = .thinking
        answersSinceRest += 1
        answersThisTide += 1
        story.exchanges.append(Exchange(question: question, answer: text, recording: recording, uncertain: uncertain))
        model.upsert(story)
        if !storyIDs.contains(story.id) { storyIDs.append(story.id) }

        let turn = await guide.respond(to: text, context())
        guard g == generation else { return }

        story.exchanges[story.exchanges.count - 1].reflection = turn.reflection
        model.upsert(story)
        washUp(turn.keepsakes)

        switch turn.feeling {
        case .distressed:
            if !loggedDistress { model.noteDistress(); loggedDistress = true }
        case .harmDisclosed:
            model.noteDisclosure()
        default:
            break
        }
        if turn.wasUnsure {
            unsureInARow += 1
            if unsureInARow >= 2 { unsureInARow = 0 }
        } else {
            unsureInARow = 0
        }

        if isLighthouse {
            await climb(after: turn, generation: g)
        } else {
            await deliver(turn, generation: g)
        }
    }

    /// The Lighthouse: five questions about meaning, each one lighting its own lantern.
    private func climb(after turn: GuideTurn, generation g: Int) async {
        let l = language
        if turn.feeling == .distressed || turn.feeling == .harmDisclosed {
            await deliver(turn, generation: g)
            return
        }
        guard let next = model.journal.nextLighthousePrompt else {
            var last = GuideTurn(reflection: turn.reflection, question: l.pick("Your lighthouse is lit. Thank you for every word.", "Mae eich goleudy wedi'i oleuo. Diolch am bob gair."))
            last.offerRest = true
            await deliver(last, generation: g)
            guard g == generation else { return }
            rest()
            return
        }
        story = Story(island: .lighthouse, promptIndex: next)
        if answersSinceRest >= 3 {
            var pause = GuideTurn(reflection: turn.reflection, question: l.pick("That's a lovely place to rest. Shall we climb a little higher another day?", "Dyna le hyfryd i orffwys. Gawn ni ddringo ychydig yn uwch ddiwrnod arall?"))
            pause.offerRest = true
            await deliver(pause, generation: g)
            return
        }
        await deliver(GuideTurn(reflection: turn.reflection, question: IslandID.lighthouse.questions(l)[next]), generation: g)
    }

    // MARK: Keepsakes wash up, each with a soft chime

    private func washUp(_ found: [KeepsakeCandidate]) {
        for candidate in found {
            let (keepsake, isNew) = model.addKeepsake(candidate, island: island, storyID: story.id)
            if let i = keepsakes.firstIndex(where: { $0.id == keepsake.id }) {
                keepsakes[i] = keepsake
            } else {
                keepsakes.append(keepsake)
                if isNew || keepsake.sentences.count > 1 { keepsakeQueue.append(keepsake) }
            }
        }
        showNextKeepsake()
    }

    private func showNextKeepsake() {
        guard !showingKeepsakes, !keepsakeQueue.isEmpty else { return }
        showingKeepsakes = true
        let k = keepsakeQueue.removeFirst()
        arrivingKeepsake = k
        model.sounds.play(.keepsake, volume: 0.55)
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            arrivingKeepsake = nil
            try? await Task.sleep(nanoseconds: 500_000_000)
            showingKeepsakes = false
            showNextKeepsake()
        }
    }

    // MARK: The storyteller's choices

    /// The light is the only thing that ever needs tapping.
    func orbTapped() {
        switch phase {
        case .speaking:
            model.voice.stop()
        case .listening:
            model.listener.finishNow()
        case .waiting:
            Task { [weak self] in
                guard let self else { return }
                if await self.model.listener.ensurePermission() {
                    await self.listen(generation: self.generation)
                } else {
                    self.phase = .typing
                }
            }
        case .offeringRest:
            keepGoing()
        default:
            break
        }
    }

    func startTyping() {
        generation += 1
        model.voice.stop()
        model.listener.cancel()
        phase = .typing
    }

    func submitTyped(_ text: String) {
        guard !text.trimmed.isEmpty else { return }
        generation += 1
        let g = generation
        Task { await submit(text.trimmed, recording: nil, uncertain: false, generation: g) }
    }

    func cancelTyping() {
        phase = .waiting
    }

    /// Keep going is always allowed.
    func keepGoing() {
        generation += 1
        let g = generation
        model.voice.stop()
        answersSinceRest = 0
        if !isLighthouse {
            story = Story(island: island)
        } else if model.journal.nextLighthousePrompt == nil {
            rest()
            return
        }
        Task { await open(generation: g) }
    }

    /// The tide goes out.
    func rest() {
        guard phase != .ended else { return }
        generation += 1
        model.voice.stop()
        model.listener.cancel()
        phase = .ended
        model.finishTide(self)
    }

    /// Asks the current question again, slowly.
    func repeatQuestion() {
        generation += 1
        let g = generation
        model.listener.cancel()
        Task {
            phase = .speaking
            await model.voice.say(question, language: language)
            guard g == generation else { return }
            await listenIfWanted(generation: g)
        }
    }
}
