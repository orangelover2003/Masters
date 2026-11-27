import Foundation

/// What Tideline knows when it decides what to say next.
struct GuideContext {
    var island: IslandID
    var language: Language
    var storytellerName: String
    var familyContact: String
    /// This story so far, oldest first. The last exchange holds the newest answer.
    var exchanges: [Exchange]
    /// Every answer in this tide (across stories), for pacing.
    var answersThisTide: Int
    var unsureInARow: Int
    var usedDetails: Set<String>
    var usedQuestions: Set<String>
    var elapsed: TimeInterval
    var journal: LifeJournal
    var bottle: Bottle?
    var lighthousePrompt: Int?
}

struct GuideTurn {
    var reflection: String?
    var question: String
    var offerRest = false
    var feeling: Feeling = .calm
    var keepsakes: [KeepsakeCandidate] = []
    var followedDetail: String?
    var language: Language?
    var wasUnsure = false
}

protocol Guide {
    func opening(_ context: GuideContext) async -> GuideTurn
    func respond(to answer: String, _ context: GuideContext) async -> GuideTurn
}

/// The rules from "How Tideline talks", in code. Runs entirely on the device.
struct GentleGuide: Guide {

    static let restAfterAnswers = 4
    static let tideLength: TimeInterval = 9 * 60

    func opening(_ c: GuideContext) async -> GuideTurn {
        let l = c.language
        if c.island == .lighthouse {
            let index = c.lighthousePrompt ?? 0
            return GuideTurn(question: IslandID.lighthouse.questions(l)[min(index, 4)])
        }
        if let bottle = c.bottle {
            let intro = l.pick("\(bottle.from) asks:", "Mae \(bottle.from) yn gofyn:")
            return GuideTurn(reflection: intro, question: bottle.question)
        }
        let told = c.journal.stories(on: c.island).count
        // Threads: once a few islands are lit, gently link what keeps coming back — always as a question.
        if told >= 1, c.journal.glowingIslandCount >= 1, told % 3 == 1,
           let thread = c.journal.thread(touching: c.island),
           !c.usedQuestions.contains(where: { $0.contains(thread.0.name) }) {
            let name = thread.0.name
            let a = thread.1, b = thread.2
            let question = l.pick(
                "You mentioned \(name) at \(a.name(l)), and again at \(b.name(l)). Does \(name) keep coming back for you?",
                "Fe sonioch chi am \(name) yn \(a.name(l)), ac eto yn \(b.name(l)). Ydy \(name) yn dal i ddod yn ôl atoch chi?")
            return GuideTurn(question: question, followedDetail: Keepsake.key(name))
        }
        let asked = Set(c.journal.stories(on: c.island).map(\.opening)).union(c.usedQuestions)
        let bank = c.island.questions(l)
        let question = bank.first { !asked.contains($0) } ?? bank[told % bank.count]
        return GuideTurn(question: question)
    }

    func respond(to answer: String, _ c: GuideContext) async -> GuideTurn {
        var l = c.language
        if Understanding.looksWelsh(answer) { l = .welsh } else if l == .welsh && answer.wordCount >= 4 && !Understanding.looksWelsh(answer) { l = .english }
        let names: Set<String> = [Keepsake.key(c.storytellerName), Keepsake.key(c.storytellerName.split(separator: " ").first.map(String.init) ?? "")]
        let found = KeepsakeFinder.find(in: answer, language: l, skipping: names)
        var turn = GuideTurn(question: "", keepsakes: found, language: l)
        let answered = c.answersThisTide
        let restDue = answered >= Self.restAfterAnswers || c.elapsed >= Self.tideLength

        switch Understanding.feeling(of: answer) {
        case .harmDisclosed:
            let who = c.familyContact.trimmed.isEmpty ? l.pick("someone who cares about you", "rhywun sy'n gofalu amdanoch chi") : c.familyContact
            turn.feeling = .harmDisclosed
            turn.reflection = l.pick("Thank you for telling me. You deserve to feel safe.", "Diolch am ddweud wrtha i. Rydych chi'n haeddu teimlo'n ddiogel.")
            turn.question = l.pick("I'll let \(who) know, so they can help. Shall we rest for now?", "Bydda i'n rhoi gwybod i \(who), er mwyn iddyn nhw helpu. Gawn ni orffwys am nawr?")
            turn.offerRest = true
            return turn
        case .distressed:
            turn.feeling = .distressed
            turn.reflection = l.pick("That sounds hard, and it's alright to feel it.", "Mae hynny'n swnio'n anodd, ac mae'n iawn i deimlo felly.")
            turn.question = l.pick("Shall we rest here a while, or sail somewhere gentler?", "Gawn ni orffwys fan hyn am ychydig, neu hwylio i rywle tawelach?")
            turn.offerRest = true
            return turn
        case .tender:
            turn.feeling = .tender
            let person = found.first { $0.kind == .person }?.name
            turn.reflection = person.map { l.pick("\($0) sounds like they meant a great deal to you.", "Mae'n swnio fel bod \($0) yn golygu llawer i chi.") }
                ?? l.pick("That sounds like it still matters a great deal.", "Mae'n swnio fel bod hynny'n dal i olygu llawer.")
            if restDue {
                turn.question = restLine(l)
                turn.offerRest = true
            } else {
                turn.question = lighterQuestion(c, l)
            }
            return turn
        case .calm:
            break
        }

        if Understanding.isUnsure(answer) {
            turn.wasUnsure = true
            turn.reflection = l.pick("That's alright, there's no hurry.", "Mae hynny'n iawn, does dim brys.")
            if c.unsureInARow == 0 {
                let options = c.island.eitherOr(l).filter { !c.usedQuestions.contains($0) }
                turn.question = options.first ?? c.island.eitherOr(l)[0]
            } else {
                // A second "I don't know" moves somewhere lighter.
                turn.question = lighterQuestion(c, l)
            }
            return turn
        }

        turn.reflection = Understanding.reflection(of: answer, language: l)

        if restDue {
            turn.question = restLine(l)
            turn.offerRest = true
            return turn
        }

        // Follow their lead: go deeper into a detail they just gave.
        let fresh = found.filter { !c.usedDetails.contains(Keepsake.key($0.name)) }
        let priority: [KeepsakeKind] = [.song, .person, .thing, .food, .creature, .place]
        if let detail = priority.lazy.compactMap({ kind in fresh.first { $0.kind == kind } }).first {
            turn.question = followUp(on: detail, l, variant: c.exchanges.count + answer.count)
            turn.followedDetail = Keepsake.key(detail.name)
        } else {
            let gentle = gentleFollowUps(l).filter { !c.usedQuestions.contains($0) }
            turn.question = gentle.isEmpty ? lighterQuestion(c, l) : gentle[(answer.count + c.exchanges.count) % gentle.count]
        }
        return turn
    }

    // MARK: Lines

    func restLine(_ l: Language) -> String {
        l.pick("That's a lovely place to rest. Shall we come back tomorrow?", "Dyna le hyfryd i orffwys. Gawn ni ddod yn ôl yfory?")
    }

    func lighterQuestion(_ c: GuideContext, _ l: Language) -> String {
        let bank = IslandID.sunlitBay.questions(l).filter { !c.usedQuestions.contains($0) }
        return bank.first ?? IslandID.sunlitBay.questions(l)[0]
    }

    func gentleFollowUps(_ l: Language) -> [String] {
        l == .english
            ? ["What could you hear around you?", "Who else was there with you?", "What did it smell like?", "What were you wearing?", "What happened next?", "What colour do you see when you picture it?", "Who would you have told about it?"]
            : ["Beth allech chi ei glywed o'ch cwmpas?", "Pwy arall oedd yno gyda chi?", "Sut oedd yr arogl?", "Beth oeddech chi'n ei wisgo?", "Beth ddigwyddodd nesaf?", "Pa liw welwch chi wrth ddychmygu'r peth?", "Wrth bwy fyddech chi wedi dweud amdano?"]
    }

    func followUp(on detail: KeepsakeCandidate, _ l: Language, variant: Int) -> String {
        let n = detail.name
        let ref: String = {
            if n.contains("'s ") || n.first?.isUppercase == true || n.lowercased().hasPrefix("the ") { return n }
            return "the \(n)"
        }()
        let options: [String]
        switch (detail.kind, l) {
        case (.person, .english): options = ["What was \(n) like to be around?", "What do you see when you picture \(n)?", "What would \(n) say if they walked in now?", "What did \(n) do that made you smile?"]
        case (.place, .english): options = ["What could you hear at \(ref)?", "What did \(ref) smell like?", "Who would you find at \(ref)?", "What did \(ref) look like as you walked in?"]
        case (.thing, .english): options = ["Who did \(ref) belong to?", "What did \(ref) look like up close?", "Where did \(ref) live in the house?", "What did \(ref) feel like in your hands?"]
        case (.song, .english): options = ["Where were you when you heard \"\(n)\"?", "Who would you dance to \"\(n)\" with?", "What does \"\(n)\" bring back for you?"]
        case (.food, .english): options = ["Who made \(ref)?", "What did \(ref) taste like?", "Where did you sit to eat \(ref)?"]
        case (.creature, .english): options = ["What was \(ref) like?", "What mischief did \(ref) get up to?", "Who looked after \(ref)?"]
        case (.person, .welsh): options = ["Sut berson oedd \(n)?", "Beth welwch chi wrth feddwl am \(n)?", "Beth oedd \(n) yn ei wneud oedd yn gwneud i chi wenu?"]
        case (.place, .welsh): options = ["Beth allech chi ei glywed yno?", "Sut oedd yr arogl yno?", "Pwy fyddech chi'n eu gweld yno?"]
        case (.thing, .welsh): options = ["\(n.capitalisedFirst) – dywedwch fwy wrtha i.", "\(n.capitalisedFirst) – i bwy oedd yn perthyn?"]
        case (.song, .welsh): options = ["Ble oeddech chi pan glywsoch chi “\(n)”?", "Gyda phwy fyddech chi'n dawnsio i “\(n)”?"]
        case (.food, .welsh): options = ["Pwy oedd yn gwneud \(n)?", "Ble oeddech chi'n eistedd i fwyta \(n)?"]
        case (.creature, .welsh): options = ["Sut un oedd \(n)?", "Pwy oedd yn gofalu am \(n)?"]
        }
        return options[abs(variant) % options.count]
    }
}
