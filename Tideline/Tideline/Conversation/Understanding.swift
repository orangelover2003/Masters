import Foundation
import NaturalLanguage

/// A detail worth keeping, found in the storyteller's own sentence.
struct KeepsakeCandidate: Hashable {
    var name: String
    var kind: KeepsakeKind
    var sentence: String
}

enum Feeling {
    case calm
    /// Grief or a hard memory mentioned in passing: acknowledge it, don't probe, move somewhere lighter.
    case tender
    /// Upset, frightened or confused now: acknowledge, comfort, offer a rest.
    case distressed
    /// A disclosure of current harm: respond supportively and alert the nominated contact.
    case harmDisclosed
}

/// Plain, auditable reading of an answer. Nothing here interprets or diagnoses; it only notices.
enum Understanding {

    // MARK: Sentences

    static func sentences(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        var out: [String] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let s = String(text[range]).trimmed
            if !s.isEmpty { out.append(s) }
            return true
        }
        return out.isEmpty ? [text.trimmed] : out
    }

    // MARK: Language — Tideline follows the person if they switch mid-story.

    static func looksWelsh(_ text: String) -> Bool {
        let markers: Set<String> = ["mae", "roedd", "oedd", "rydw", "dw", "fy", "ein", "gyda", "wedi", "hefyd", "iawn", "ddim", "efo", "yr", "ac", "mewn", "pan", "achos", "felly", "gwybod", "cofio", "dyna", "nhw", "chi", "fi", "ni", "bod", "byddai", "roeddwn", "oeddwn", "hi'n", "fe", "yng", "ym", "i'r", "o'r", "a'r"]
        let words = text.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
        guard words.count >= 3 else { return false }
        let hits = words.filter { markers.contains($0) }.count
        return Double(hits) / Double(words.count) > 0.18 && hits >= 2
    }

    // MARK: Unsure answers get an errorless either/or.

    static func isUnsure(_ text: String) -> Bool {
        let t = text.lowercased().replacingOccurrences(of: "’", with: "'")
        let phrases = ["don't know", "dont know", "do not know", "can't remember", "cant remember", "cannot remember", "not sure", "no idea", "i forget", "forgotten", "don't recall", "dunno", "can't think", "nothing really",
                       "ddim yn gwybod", "dim yn gwybod", "dwn i ddim", "wn i ddim", "sai'n gwybod", "dim syniad", "ddim yn cofio", "dim yn cofio", "ddim yn siŵr", "dim yn siwr", "anghofio"]
        if phrases.contains(where: { t.contains($0) }) && text.wordCount < 14 { return true }
        let stripped = t.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        return ["", "um", "erm", "hmm", "no", "pass", "na", "nage", "dim"].contains(stripped)
    }

    // MARK: Feelings

    static func feeling(of text: String) -> Feeling {
        let t = " " + text.lowercased().replacingOccurrences(of: "’", with: "'") + " "
        let harm = ["hits me", "hit me", "hurts me", "hurting me", "takes my money", "took my money", "taking my money", "steals from me", "stealing from me", "won't let me eat", "doesn't feed me", "not fed", "locks me in", "locked me in", "shouts at me", "pushed me", "rough with me", "scared of him", "scared of her", "afraid of him", "afraid of her",
                    "taro fi", "cymryd fy arian", "dwyn fy arian", "ofn arno fe", "ofn arni hi"]
        if harm.contains(where: { t.contains($0) }) { return .harmDisclosed }
        let distress = ["i'm crying", "i am crying", "makes me cry", "i'm upset", "i am upset", "so upset", "i'm frightened", "i am frightened", "i'm scared", "i am scared", "where am i", "i'm confused", "i am confused", "i want to go home", "don't want to talk", "do not want to talk", "can't talk about", "too painful", "please stop", "leave me alone",
                        "rwy'n crio", "dw i'n crio", "ofn arna i", "ble ydw i", "ddim eisiau siarad", "rhy boenus", "wedi drysu"]
        if distress.contains(where: { t.contains($0) }) { return .distressed }
        let tender = [" died", " passed away", " passed on", " funeral", " lost him", " lost her", " lost my", " miss him", " miss her", " i miss", " the war", " bomb", " killed", " grief", " cancer", " widow", " sad ", " lonely", " cried",
                      " marw", " angladd", " hiraeth", " rhyfel", " trist", " unig", " colli "]
        if tender.contains(where: { t.contains($0) }) { return .tender }
        return .calm
    }

    // MARK: Reflections hand back their own words, one sentence, no gushing.

    static func reflection(of answer: String, language: Language, avoiding detail: String? = nil) -> String? {
        let candidates = sentences(answer)
        guard !candidates.isEmpty else { return nil }
        // Prefer the sentence with the most concrete detail.
        let scored = candidates.map { s -> (String, Int) in
            let found = KeepsakeFinder.find(in: s, language: language).count
            return (s, found * 3 + min(s.wordCount, 12))
        }
        guard var chosen = scored.max(by: { $0.1 < $1.1 })?.0 else { return nil }
        chosen = clause(from: chosen, maxWords: 13)
        if chosen.wordCount < 2 { return nil }

        switch language {
        case .english:
            var swapped = swapPerson(chosen)
            swapped = swapped.trimmingCharacters(in: CharacterSet(charactersIn: ".!?,;: ")).capitalisedFirst
            return swapped + "."
        case .welsh:
            let quoted = chosen.trimmingCharacters(in: CharacterSet(charactersIn: ".!?,;: "))
            return "“\(quoted).”"
        }
    }

    /// Keeps the part of a long sentence that carries the detail.
    static func clause(from sentence: String, maxWords: Int) -> String {
        if sentence.wordCount <= maxWords { return sentence }
        let parts = sentence.components(separatedBy: CharacterSet(charactersIn: ",;:–—")).map(\.trimmed).filter { $0.wordCount >= 3 }
        if let best = parts.first(where: { $0.wordCount <= maxWords }) { return best }
        let words = sentence.split(separator: " ").prefix(maxWords)
        return words.joined(separator: " ")
    }

    /// "I had my Nan's tin bath" → "You had your Nan's tin bath"
    static func swapPerson(_ text: String) -> String {
        let map: [String: String] = [
            "i": "you", "me": "you", "my": "your", "mine": "yours", "myself": "yourself",
            "we": "you", "us": "you", "our": "your", "ours": "yours", "ourselves": "yourselves",
            "i'm": "you're", "i've": "you've", "i'd": "you'd", "i'll": "you'll",
            "we're": "you're", "we've": "you've", "we'd": "you'd", "we'll": "you'll", "am": "are"
        ]
        let tokens = text.replacingOccurrences(of: "’", with: "'").split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var out: [String] = []
        var previous = ""
        for token in tokens {
            let lead = token.prefix(while: { !$0.isLetter && $0 != "'" })
            let tail = String(token.reversed().prefix(while: { !$0.isLetter })).reversed()
            guard lead.count < token.count else {
                out.append(token)
                continue
            }
            let core = String(token.dropFirst(lead.count).dropLast(tail.count))
            let lower = core.lowercased()
            var replacement = core
            if let swap = map[lower] {
                replacement = swap
            } else if lower == "was" && (previous == "i" || previous == "we") {
                replacement = "were"
            }
            out.append(String(lead) + replacement + String(tail))
            previous = lower
        }
        return out.joined(separator: " ")
    }
}

/// Pulls people, places, things, songs, tastes and creatures from what was said.
enum KeepsakeFinder {

    static func find(in answer: String, language: Language, skipping names: Set<String> = []) -> [KeepsakeCandidate] {
        var found: [KeepsakeCandidate] = []
        var seen = Set<String>()
        func add(_ name: String, _ kind: KeepsakeKind, _ sentence: String) {
            let clean = name.trimmed.trimmingCharacters(in: CharacterSet(charactersIn: ".,!?;:'\""))
            guard clean.count >= 2, clean.count <= 40 else { return }
            let key = Keepsake.key(clean)
            guard !seen.contains(key), !skipping(key, names) else { return }
            // A more specific find replaces a vaguer one ("pocket watch" over "watch").
            if let i = found.firstIndex(where: { key.contains(Keepsake.key($0.name)) }) {
                seen.remove(Keepsake.key(found[i].name)); found.remove(at: i)
            }
            if found.contains(where: { Keepsake.key($0.name).contains(key) }) { return }
            seen.insert(key)
            found.append(KeepsakeCandidate(name: clean, kind: kind, sentence: sentence))
        }

        for sentence in Understanding.sentences(answer) {
            quotedTitles(sentence, add)
            namedPets(sentence, add)
            kin(sentence, language, add)
            if language == .english { namedThings(sentence, add) }
            lexicon(sentence, language, add)
            if language == .english { theCapitalised(sentence, add) }
        }
        return Array(found.prefix(5))
    }

    private static func skipping(_ key: String, _ names: Set<String>) -> Bool {
        let banned: Set<String> = ["i", "tideline", "god", "mr", "mrs", "miss", "christmas", "sunday", "monday", "saturday", "friday", "easter", "nadolig"]
        return banned.contains(key) || names.contains(key)
    }

    private static func matches(_ pattern: String, in text: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> [[String]] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
            (0..<m.numberOfRanges).map { i in
                let r = m.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
        }
    }

    // "Blue Moon", “Calon Lân”
    private static func quotedTitles(_ s: String, _ add: (String, KeepsakeKind, String) -> Void) {
        for m in matches("[\"“']([^\"”']{2,40})[\"”']", in: s, options: []) {
            let title = m[1]
            guard title.wordCount <= 7, title.first?.isUppercase == true else { continue }
            let lower = s.lowercased()
            let film = ["film", "picture", "pictures", "cinema", "watched", "movie"].contains { lower.contains($0) }
            add(title, film ? .thing : .song, s)
        }
    }

    // "a canary called Joey", "our dog Bob"
    private static func namedPets(_ s: String, _ add: (String, KeepsakeKind, String) -> Void) {
        let animals = "dog|cat|canary|budgie|horse|pony|rabbit|terrier|parrot|spaniel|collie|kitten|puppy|tortoise|goat|ci|cath"
        for m in matches("\\b(\(animals))\\s+(?:called\\s+|named\\s+|o'r enw\\s+)?([A-Z][a-z]+)\\b", in: s, options: []) {
            add(m[2], .creature, s)
        }
    }

    // "my Grandad's pocket watch", "my brother Gareth", "Mam"
    private static func kin(_ s: String, _ language: Language, _ add: (String, KeepsakeKind, String) -> Void) {
        let english = "grandad|granddad|grandpa|grandfather|grandma|grandmother|gran|granny|nan|nana|nanna|nain|taid|mam|mum|mother|mam-gu|dad|father|tad-cu|brother|sister|auntie|aunty|aunt|uncle|husband|wife|son|daughter|cousin|best friend|friend|teacher|boss|neighbour|sweetheart"
        if language == .english {
            for m in matches("(?i:\\b(?:my|our|me)\\s+(\(english)))(?:'s\\s+((?:[a-z]+\\s+)?[a-z]+))?(?:\\s+([A-Z][a-z]+))?", in: s.replacingOccurrences(of: "’", with: "'"), options: []) {
                let relation = m[1].lowercased()
                if !m[2].isEmpty, let object = trimmedObject(m[2]) {
                    add("\(relation.capitalisedFirst)'s \(object)", .thing, s)
                }
                if !m[3].isEmpty, m[3] != "I" {
                    add(m[3], .person, s)
                } else if ["friend", "best friend", "teacher", "boss", "neighbour", "brother", "sister", "son", "daughter", "cousin", "husband", "wife", "uncle", "aunt", "auntie", "aunty", "sweetheart"].contains(relation) {
                    add("\(relation.capitalisedFirst)", .person, s)
                } else {
                    add(relation.capitalisedFirst, .person, s)
                }
            }
            // A bare "Mam" or "Dad" in the middle of a sentence is a person too.
            for m in matches("(?<![A-Za-z])(Mam|Mum|Dad|Nan|Nana|Gran|Grandad|Grandma|Mam-gu|Tad-cu|Nain|Taid)(?![a-z])", in: s, options: []) {
                add(m[1], .person, s)
            }
        } else {
            let welsh: [(String, String)] = [("mam", "Mam"), ("nhad", "Dad"), ("tad", "Dad"), ("mam-gu", "Mam-gu"), ("nhad-cu", "Tad-cu"), ("nain", "Nain"), ("nhaid", "Taid"), ("mrawd", "Brawd"), ("chwaer", "Chwaer"), ("modryb", "Modryb"), ("ewythr", "Ewythr"), ("ngŵr", "Gŵr"), ("ngwr", "Gŵr"), ("ngwraig", "Gwraig"), ("mab", "Mab"), ("merch", "Merch"), ("ffrind", "Ffrind")]
            let lower = s.lowercased()
            for (form, base) in welsh where lower.contains("fy \(form)") || lower.contains("ein \(form)") {
                add(base, .person, s)
            }
        }
    }

    private static func trimmedObject(_ phrase: String) -> String? {
        let stop: Set<String> = ["and", "but", "was", "were", "is", "had", "that", "which", "who", "on", "in", "at", "to", "with", "from", "for", "of", "the", "a", "an", "it", "he", "she", "they", "we", "i", "house", "place"]
        let words = phrase.lowercased().split(separator: " ").map(String.init)
        var kept: [String] = []
        for w in words { if stop.contains(w) { break }; kept.append(w) }
        guard !kept.isEmpty else { return nil }
        return kept.joined(separator: " ")
    }

    // People and places that the language tagger recognises by name.
    private static func namedThings(_ s: String, _ add: (String, KeepsakeKind, String) -> Void) {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = s
        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .joinNames]
        tagger.enumerateTags(in: s.startIndex..<s.endIndex, unit: .word, scheme: .nameType, options: options) { tag, range in
            let word = String(s[range])
            switch tag {
            case .some(.personalName): add(word, .person, s)
            case .some(.placeName): add(word, .place, s)
            case .some(.organizationName): add(word, .place, s)
            default: break
            }
            return true
        }
    }

    // "the Odeon", "the Top Rank"
    private static func theCapitalised(_ s: String, _ add: (String, KeepsakeKind, String) -> Void) {
        for m in matches("\\bthe\\s+((?:[A-Z][a-z']+)(?:\\s+[A-Z][a-z']+){0,2})", in: s, options: []) {
            add("the \(m[1])", .place, s)
        }
    }

    // Concrete nouns worth keeping, with one describing word if there is one.
    private static func lexicon(_ s: String, _ language: Language, _ add: (String, KeepsakeKind, String) -> Void) {
        let lists: [(KeepsakeKind, [String])] = language == .english ? englishLexicon : welshLexicon
        let lower = s.lowercased()
        for (kind, words) in lists {
            for word in words where containsWord(lower, word) {
                let name = language == .english ? withModifier(word, in: s) : word
                add(name, kind, s)
            }
        }
    }

    private static func containsWord(_ text: String, _ word: String) -> Bool {
        guard let range = text.range(of: word) else { return false }
        let before = range.lowerBound == text.startIndex ? " " : text[text.index(before: range.lowerBound)]
        let after = range.upperBound == text.endIndex ? " " : text[range.upperBound]
        return !before.isLetter && (!after.isLetter || (after == "s" && !word.hasSuffix("s")))
    }

    /// "a tin bath" → "tin bath"; "the steelworks" → "steelworks"
    private static func withModifier(_ word: String, in sentence: String) -> String {
        let lower = sentence.lowercased()
        guard let range = lower.range(of: word) else { return word }
        let before = lower[lower.startIndex..<range.lowerBound].split(separator: " ")
        guard let previous = before.last.map(String.init)?.trimmingCharacters(in: .punctuationCharacters) else { return word }
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = sentence
        let modifiers: Set<String> = ["tin", "old", "little", "big", "blue", "red", "green", "yellow", "white", "black", "pink", "brown", "golden", "silver", "best", "front", "back", "first", "new", "wooden", "brass", "pocket", "sunday", "christmas", "polka", "kitchen"]
        if modifiers.contains(previous) { return "\(previous) \(word)" }
        var isAdjective = false
        let start = sentence.index(sentence.startIndex, offsetBy: max(0, lower.distance(from: lower.startIndex, to: range.lowerBound) - previous.count - 1), limitedBy: sentence.endIndex) ?? sentence.startIndex
        tagger.enumerateTags(in: start..<sentence.endIndex, unit: .word, scheme: .lexicalClass, options: [.omitWhitespace, .omitPunctuation]) { tag, r in
            if sentence[r].lowercased() == previous { isAdjective = (tag == .adjective) }
            return false
        }
        return isAdjective ? "\(previous) \(word)" : word
    }

    static let englishLexicon: [(KeepsakeKind, [String])] = [
        (.food, ["bara brith", "welsh cakes", "welshcakes", "cawl", "faggots", "laverbread", "cockles", "fish and chips", "sherbet lemons", "pear drops", "humbugs", "toffee", "rice pudding", "bread pudding", "trifle", "roast lamb", "roast beef", "scones", "jam tarts", "candyfloss", "ice cream", "dripping", "rock cakes", "custard", "gravy", "stew", "teisen lap", "lobscouse"]),
        (.thing, ["tin bath", "pocket watch", "wireless", "gramophone", "record player", "piano", "bicycle", "bike", "scooter", "pram", "dress", "coat", "hat", "sandal", "locket", "brooch", "wedding ring", "clock", "kettle", "range", "mangle", "bakestone", "torch", "kite", "doll", "teddy", "marbles", "conkers", "skipping rope", "hopscotch", "kick the can", "train set", "camera", "photograph", "car", "motorbike", "caravan", "suitcase", "uniform", "apron", "medal", "bible", "hymn book", "quilt", "armchair", "allotment", "rocking chair", "sewing machine", "typewriter", "football", "cricket bat", "fishing rod"]),
        (.place, ["steelworks", "chapel", "church", "colliery", "pit", "mill", "docks", "factory", "market", "beach", "the sea", "seaside", "river", "park", "pub", "farm", "mountain", "valley", "station", "dance hall", "ballroom", "pier", "funfair", "lido", "cinema", "school", "harbour", "shop", "bakery", "cottage", "allotment"]),
        (.creature, ["canary", "budgie", "pony", "horse", "rabbit", "hens", "chickens", "goldfish", "tadpoles", "crabs", "seagulls", "terrier", "sheepdog", "collie", "kitten", "puppy", "tortoise"])
    ]

    static let welshLexicon: [(KeepsakeKind, [String])] = [
        (.food, ["bara brith", "cawl", "picau ar y maen", "pice ar y maen", "cacennau cri", "teisen lap", "lobsgows", "bara lawr", "cocos", "taffi", "pwdin reis"]),
        (.thing, ["bath tun", "wats", "watsh", "weiarles", "radio", "piano", "beic", "ffrog", "côt", "het", "modrwy", "cloc", "tegell", "barcud", "dol", "car", "carafán", "medal", "beibl", "llyfr emynau", "cwilt", "cadair siglo", "peiriant gwnïo"]),
        (.place, ["gwaith dur", "capel", "eglwys", "pwll glo", "melin", "dociau", "ffatri", "marchnad", "traeth", "glan y môr", "afon", "parc", "tafarn", "fferm", "mynydd", "cwm", "gorsaf", "neuadd ddawns", "ffair", "sinema", "ysgol", "siop", "bwthyn"]),
        (.creature, ["caneri", "merlen", "ceffyl", "cwningen", "ieir", "pysgodyn aur", "penbyliaid", "crancod", "gwylanod", "ci defaid"])
    ]
}
