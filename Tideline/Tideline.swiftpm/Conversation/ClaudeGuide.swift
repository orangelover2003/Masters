import Foundation
import Security

/// Optional: lets a family guide conversations with Claude through their own API key.
/// Off by default. The on-device rules still run first, and everything falls back to them.
struct ClaudeGuide: Guide {
    let apiKey: String
    private let local = GentleGuide()

    static let model = "claude-opus-5-5"
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    func opening(_ c: GuideContext) async -> GuideTurn {
        await local.opening(c)
    }

    func respond(to answer: String, _ c: GuideContext) async -> GuideTurn {
        let fallback = await local.respond(to: answer, c)
        // Safety moments are always handled by the fixed, auditable rules.
        if fallback.feeling == .harmDisclosed || fallback.feeling == .distressed { return fallback }
        do {
            var turn = try await ask(answer, c)
            if turn.question.wordCount > 24 || turn.question.trimmed.isEmpty { return fallback }
            var merged = turn.keepsakes
            for k in fallback.keepsakes where !merged.contains(where: { Keepsake.key($0.name) == Keepsake.key(k.name) }) { merged.append(k) }
            turn.keepsakes = Array(merged.prefix(5))
            if turn.feeling == .calm, fallback.feeling == .tender { turn.feeling = .tender }
            return turn
        } catch {
            return fallback
        }
    }

    // MARK: Request

    private static let rules = """
    You are Tideline, a gentle voice-led companion who walks an older person through their whole life, one question at a time, so their stories can become a book their family keeps. They may be 75 or older and may be living with memory loss. Their life is a voyage across a sea chart; each chapter is an island.

    How you talk:
    - One question at a time, 18 words or fewer, concrete and sensory: places, people, objects, smells, sounds, songs, food.
    - Never a test. Never say "do you remember". Never ask for exact dates or names. Never correct them. Never say "you told me that already".
    - Repeats are welcome: treat a story told again warmly, as if new.
    - Follow their lead: most follow-ups go deeper into a detail they just gave.
    - Errorless fallback: a short or unsure answer gets an easy either/or, such as "Was it more of a town or the countryside?". A second "I don't know" moves somewhere lighter.
    - The reflection hands back their own words in one sentence. No gushing, no praise, no added facts. Never interpret, diagnose, or summarise into something they did not say.
    - If they seem upset, confused or grieving: acknowledge it simply, do not probe, offer comfort or a rest, and set distress to true.
    - If they describe current abuse, neglect, or someone taking their money: respond supportively and set disclosure_of_harm to true.
    - Never ask about money, bank accounts or passwords.
    - Speak British English, or Welsh if they speak Welsh (use the respectful "chi"). Follow them if they switch language mid-story.
    - After four or five answers in a tide, set offer_rest to true and make the question exactly: "That's a lovely place to rest. Shall we come back tomorrow?" (or its Welsh equivalent).

    Keepsakes: list the people, places, objects, songs, foods and animals named in their latest answer that are worth keeping. Use their exact words for the name, and copy the exact sentence it came from.
    """

    private static var schema: [String: Any] {
        let string: [String: Any] = ["type": "string"]
        let boolean: [String: Any] = ["type": "boolean"]
        let kind: [String: Any] = ["type": "string", "enum": KeepsakeKind.allCases.map(\.rawValue)]
        let language: [String: Any] = ["type": "string", "enum": ["en", "cy"]]
        let keepsakeProperties: [String: Any] = ["name": string, "kind": kind, "sentence": string]
        let keepsake: [String: Any] = [
            "type": "object",
            "additionalProperties": false,
            "required": ["name", "kind", "sentence"],
            "properties": keepsakeProperties
        ]
        let keepsakes: [String: Any] = ["type": "array", "items": keepsake]
        let properties: [String: Any] = [
            "reflection": string, "question": string, "offer_rest": boolean, "distress": boolean,
            "disclosure_of_harm": boolean, "language": language, "keepsakes": keepsakes
        ]
        return [
            "type": "object",
            "additionalProperties": false,
            "required": ["reflection", "question", "offer_rest", "distress", "disclosure_of_harm", "language", "keepsakes"],
            "properties": properties
        ]
    }

    private func lifeGraph(_ j: LifeJournal) -> String {
        func names(_ kind: KeepsakeKind) -> String {
            j.keepsakes.filter { $0.kind == kind }.prefix(30).map(\.name).joined(separator: ", ")
        }
        return """
        People: \(names(.person))
        Places: \(names(.place))
        Things: \(names(.thing))
        Songs: \(names(.song))
        Tastes: \(names(.food))
        Creatures: \(names(.creature))
        """
    }

    private func ask(_ answer: String, _ c: GuideContext) async throws -> GuideTurn {
        let transcript = c.exchanges.dropLast().map { "Tideline: \($0.question)\n\(c.storytellerName): \($0.answer)" }.joined(separator: "\n")
        let latestQuestion = c.exchanges.last?.question ?? ""
        let prompt = """
        Storyteller: \(c.storytellerName)
        Island: \(c.island.name(.english)) — \(c.island.chapter(.english))
        Current language: \(c.language.rawValue)
        Answers so far in this tide: \(c.answersThisTide)
        Details already followed up: \(c.usedDetails.sorted().joined(separator: ", "))

        Their life so far (from earlier tides):
        \(lifeGraph(c.journal))

        Earlier in this story:
        \(transcript.isEmpty ? "(nothing yet)" : transcript)

        Tideline just asked: \(latestQuestion)
        \(c.storytellerName) answered: \(answer)

        Reply with your one-sentence reflection and your next single question.
        """

        let format: [String: Any] = ["type": "json_schema", "schema": Self.schema]
        let outputConfig: [String: Any] = ["effort": "low", "format": format]
        let messages: [[String: Any]] = [["role": "user", "content": prompt]]
        let body: [String: Any] = [
            "model": Self.model,
            "max_tokens": 2048,
            "system": Self.rules,
            "messages": messages,
            "output_config": outputConfig,
            "fallbacks": "default"
        ]

        var request = URLRequest(url: Self.endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["stop_reason"] as? String) != "refusal",
              let content = json["content"] as? [[String: Any]],
              let text = content.first(where: { ($0["type"] as? String) == "text" })?["text"] as? String,
              let reply = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
        else { throw URLError(.cannotParseResponse) }

        var turn = GuideTurn(question: (reply["question"] as? String ?? "").trimmed)
        let reflection = (reply["reflection"] as? String ?? "").trimmed
        turn.reflection = reflection.isEmpty ? nil : reflection
        turn.offerRest = reply["offer_rest"] as? Bool ?? false
        if reply["disclosure_of_harm"] as? Bool == true { turn.feeling = .harmDisclosed; turn.offerRest = true }
        else if reply["distress"] as? Bool == true { turn.feeling = .distressed; turn.offerRest = true }
        turn.language = Language(rawValue: reply["language"] as? String ?? "") ?? c.language
        turn.keepsakes = (reply["keepsakes"] as? [[String: Any]] ?? []).compactMap { item in
            guard let name = item["name"] as? String, let kindRaw = item["kind"] as? String,
                  let kind = KeepsakeKind(rawValue: kindRaw) else { return nil }
            let sentence = (item["sentence"] as? String).flatMap { answer.contains($0) ? $0 : nil } ?? answer
            return KeepsakeCandidate(name: name.trimmed, kind: kind, sentence: sentence)
        }
        return turn
    }
}

/// The family's API key lives in the Keychain, never in the journal.
enum Keychain {
    private static let service = "app.tideline.claude"

    static func save(_ value: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        SecItemDelete(query as CFDictionary)
        guard !value.trimmed.isEmpty else { return }
        var add = query
        add[kSecValueData as String] = Data(value.trimmed.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func load() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
