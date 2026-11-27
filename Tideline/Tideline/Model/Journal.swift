import Foundation

/// One question and the storyteller's answer, kept in their own words.
struct Exchange: Codable, Identifiable, Hashable {
    var id = UUID()
    var question: String
    var answer: String
    var reflection: String?
    /// File name of the original recording, if one was kept.
    var recording: String?
    /// Speech recognition wasn't sure; shown, not guessed.
    var uncertain = false
    var date = Date()
}

/// A story lights one lantern.
struct Story: Codable, Identifiable, Hashable {
    var id = UUID()
    var island: IslandID
    var date = Date()
    var exchanges: [Exchange] = []
    /// "Just for me" keeps a story out of the family circle and the book.
    var justForMe = false
    var bottleID: UUID?
    /// Which Lighthouse question this answers (0–4).
    var promptIndex: Int?

    var answers: [String] { exchanges.map(\.answer).map(\.trimmed).filter { !$0.isEmpty } }
    var opening: String { exchanges.first?.question ?? "" }
}

enum KeepsakeKind: String, Codable, CaseIterable, Identifiable {
    case person, place, thing, song, food, creature
    var id: String { rawValue }

    func label(_ l: Language) -> String {
        switch self {
        case .person: return l.pick("People", "Pobl")
        case .place: return l.pick("Places", "Lleoedd")
        case .thing: return l.pick("Treasures", "Trysorau")
        case .song: return l.pick("Songs", "Caneuon")
        case .food: return l.pick("Tastes", "Blasau")
        case .creature: return l.pick("Creatures", "Creaduriaid")
        }
    }

    var symbol: String {
        switch self {
        case .person: return "person.fill"
        case .place: return "house.fill"
        case .thing: return "sparkles"
        case .song: return "music.note"
        case .food: return "cup.and.saucer.fill"
        case .creature: return "pawprint.fill"
        }
    }
}

/// People, places, objects and songs pulled from their own words into a cabinet of shells.
struct Keepsake: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kind: KeepsakeKind
    /// Every sentence it came from. Repeats are welcome: new tellings are added, never replaced.
    var sentences: [String]
    var islands: [IslandID]
    var storyIDs: [UUID]
    var found = Date()

    var key: String { Keepsake.key(name) }
    static func key(_ name: String) -> String {
        var s = name.lowercased().trimmed
        for prefix in ["the ", "a ", "an ", "y ", "yr "] where s.hasPrefix(prefix) { s.removeFirst(prefix.count) }
        return s
    }
}

/// A question sent by family, washed ashore at the next tide.
struct Bottle: Codable, Identifiable, Hashable {
    var id = UUID()
    var from: String
    var question: String
    var island: IslandID
    var sent = Date()
    var opened: Date?
    var storyID: UUID?
}

struct Settings: Codable, Hashable {
    /// Multiplies the base pace of 0.85×.
    var speechSpeed: Double = 1.0
    /// Seconds of quiet before a turn is treated as over (3–5).
    var listeningPause: Double = 3.5
    var seaSounds = true
    var listenAutomatically = true
    /// Off by default. When on, the conversation is guided by Claude through the family's own API key.
    var useClaude = false
}

struct LifeJournal: Codable {
    var storytellerName = ""
    var place = ""
    var language: Language = .english
    var familyContact = ""
    var consentGiven: Date?
    var lastWeeklyConsent: Date?
    var stories: [Story] = []
    var keepsakes: [Keepsake] = []
    /// Keepsake key → photo file name. Family adds these.
    var crewPhotos: [String: String] = [:]
    var bottles: [Bottle] = []
    var letterRecipient = ""
    var distressLog: [Date] = []
    var disclosureLog: [Date] = []
    var settings = Settings()
    var isSample = false

    var isSetUp: Bool { consentGiven != nil && !storytellerName.trimmed.isEmpty }
    var firstName: String { storytellerName.split(separator: " ").first.map(String.init) ?? storytellerName }

    // MARK: Lanterns — they never go out.

    func stories(on island: IslandID) -> [Story] {
        stories.filter { $0.island == island }.sorted { $0.date < $1.date }
    }

    func lanterns(on island: IslandID) -> Int {
        if island == .lighthouse {
            return min(IslandID.lanternsPerIsland, Set(stories(on: .lighthouse).compactMap(\.promptIndex)).count)
        }
        return min(IslandID.lanternsPerIsland, stories(on: island).count)
    }

    func isGlowing(_ island: IslandID) -> Bool { lanterns(on: island) >= IslandID.lanternsPerIsland }
    var glowingIslandCount: Int { IslandID.moments.filter { isGlowing($0) }.count }
    var lighthouseOpen: Bool { glowingIslandCount >= IslandID.islandsToOpenLighthouse }
    var lighthouseLit: Bool { isGlowing(.lighthouse) }
    var totalLanterns: Int { IslandID.allCases.map { lanterns(on: $0) }.reduce(0, +) }

    /// Tideline suggests where to go next, but never insists.
    var suggestedIsland: IslandID {
        if lighthouseOpen && !lighthouseLit { return .lighthouse }
        let partial = IslandID.moments.filter { (1..<IslandID.lanternsPerIsland).contains(lanterns(on: $0)) }
        if let best = partial.max(by: { lanterns(on: $0) < lanterns(on: $1) }) { return best }
        if let fresh = IslandID.moments.first(where: { lanterns(on: $0) == 0 }) { return fresh }
        return .sunlitBay
    }

    /// The next unanswered Lighthouse question.
    var nextLighthousePrompt: Int? {
        let answered = Set(stories(on: .lighthouse).compactMap(\.promptIndex))
        return (0..<IslandID.lanternsPerIsland).first { !answered.contains($0) }
    }

    // MARK: Chapters

    /// An affectionate title built from their own details, e.g. "Tin Baths & Tadpoles".
    func chapterTitle(for island: IslandID) -> String {
        let l = language
        let preferred: [KeepsakeKind] = [.thing, .food, .song, .creature, .place]
        let found = keepsakes
            .filter { $0.islands.first == island && preferred.contains($0.kind) }
            .sorted { $0.found < $1.found }
            .map { Self.titleWord($0.name) }
        var unique: [String] = []
        for f in found where !unique.contains(f) && f.count <= 22 { unique.append(f) }
        switch unique.count {
        case 0: return island.defaultTitle(l)
        case 1: return l.pick("\(unique[0]) & Other Treasures", "\(unique[0]) a Thrysorau Eraill")
        default: return "\(unique[0]) & \(unique[1])"
        }
    }

    private static func titleWord(_ name: String) -> String {
        var s = name.trimmed.replacingOccurrences(of: "\"", with: "").replacingOccurrences(of: "“", with: "").replacingOccurrences(of: "”", with: "")
        for prefix in ["the ", "a ", "an ", "my ", "our ", "fy ", "ein "] where s.lowercased().hasPrefix(prefix) {
            s = String(s.dropFirst(prefix.count))
        }
        return s.titleCased
    }

    /// Everything family readers may see: nothing marked "just for me".
    var sharedStories: [Story] { stories.filter { !$0.justForMe } }

    var crew: [Keepsake] { keepsakes.filter { $0.kind == .person }.sorted { $0.sentences.count > $1.sentences.count } }

    var pendingBottle: Bottle? { bottles.filter { $0.opened == nil }.sorted { $0.sent < $1.sent }.first }

    /// A brief, plain-words consent check at the start of each week.
    var needsWeeklyConsent: Bool {
        guard let last = lastWeeklyConsent ?? consentGiven else { return false }
        return Date().timeIntervalSince(last) > 7 * 24 * 3600
    }

    /// Three distressed sessions in a week prompts a gentle note to the family contact.
    var distressPatternThisWeek: Bool {
        let weekAgo = Date().addingTimeInterval(-7 * 24 * 3600)
        return distressLog.filter { $0 > weekAgo }.count >= 3
    }

    // MARK: Keepsakes

    mutating func addKeepsake(name: String, kind: KeepsakeKind, sentence: String, island: IslandID, storyID: UUID) -> (Keepsake, isNew: Bool) {
        let key = Keepsake.key(name)
        if let i = keepsakes.firstIndex(where: { $0.key == key }) {
            if !keepsakes[i].sentences.contains(sentence) { keepsakes[i].sentences.append(sentence) }
            if !keepsakes[i].islands.contains(island) { keepsakes[i].islands.append(island) }
            if !keepsakes[i].storyIDs.contains(storyID) { keepsakes[i].storyIDs.append(storyID) }
            return (keepsakes[i], false)
        }
        let k = Keepsake(name: name, kind: kind, sentences: [sentence], islands: [island], storyIDs: [storyID])
        keepsakes.append(k)
        return (k, true)
    }

    /// Something that has come up on two different islands, offered back as a gentle question.
    func thread(touching island: IslandID? = nil) -> (Keepsake, IslandID, IslandID)? {
        let candidates = keepsakes.filter { $0.islands.count >= 2 && $0.kind != .person }
            + keepsakes.filter { $0.islands.count >= 2 && $0.kind == .person }
        for k in candidates {
            let a = k.islands[0], b = k.islands[1]
            if island == nil || a == island || b == island { return (k, a, b) }
        }
        return nil
    }
}

/// Stories live on this device, encrypted at rest by iOS data protection.
enum JournalStore {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("Tideline", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var journalURL: URL { folder.appendingPathComponent("journal.json") }

    static var recordingsFolder: URL {
        let url = folder.appendingPathComponent("Recordings", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var photosFolder: URL {
        let url = folder.appendingPathComponent("Photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var exportsFolder: URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Tideline", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func load() -> LifeJournal? {
        guard let data = try? Data(contentsOf: journalURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(LifeJournal.self, from: data)
    }

    static func save(_ journal: LifeJournal) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(journal) else { return }
        try? data.write(to: journalURL, options: [.atomic, .completeFileProtection])
    }

    /// One-tap deletion: every story, recording and photo.
    static func eraseEverything() {
        try? FileManager.default.removeItem(at: folder)
    }

    static func recordingURL(_ name: String) -> URL { recordingsFolder.appendingPathComponent(name) }
    static func photoURL(_ name: String) -> URL { photosFolder.appendingPathComponent(name) }
}
