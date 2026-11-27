import AVFoundation
import QuartzCore

/// Tideline's voice: warm, unhurried (0.85×), and always captioned.
@MainActor
final class Voice: NSObject, ObservableObject {
    @Published private(set) var isSpeaking = false
    @Published private(set) var caption = ""
    /// The words already spoken, so captions can glow along with the voice.
    @Published private(set) var spokenUpTo = 0

    /// Read by the orb every frame; not published to keep SwiftUI calm.
    private(set) var lastWordTime: CFTimeInterval = 0

    var speed: Double = 1.0
    var language: Language = .english
    var onSpeakingChanged: ((Bool) -> Void)?

    private let synth = AVSpeechSynthesizer()
    private var current: AVSpeechUtterance?
    private var continuation: CheckedContinuation<Void, Never>?

    override init() {
        super.init()
        synth.delegate = self
        synth.usesApplicationAudioSession = true
    }

    /// Speaks a line and returns when it has finished (or been gently stopped).
    func say(_ text: String, language: Language? = nil) async {
        let line = text.trimmed
        guard !line.isEmpty else { return }
        stop()
        caption = line
        spokenUpTo = 0
        let utterance = AVSpeechUtterance(string: line)
        utterance.rate = Float(Double(AVSpeechUtteranceDefaultSpeechRate) * 0.85 * speed)
        utterance.pitchMultiplier = 0.96
        utterance.preUtteranceDelay = 0.2
        utterance.postUtteranceDelay = 0.35
        utterance.voice = Self.bestVoice(for: language ?? self.language)
        current = utterance
        setSpeaking(true)
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            continuation = c
            synth.speak(utterance)
        }
    }

    func stop() {
        guard current != nil else { return }
        current = nil
        synth.stopSpeaking(at: .word)
        spokenUpTo = caption.count
        finish()
    }

    func clearCaption() { caption = ""; spokenUpTo = 0 }

    private func finish() {
        setSpeaking(false)
        let c = continuation
        continuation = nil
        c?.resume()
    }

    private func setSpeaking(_ value: Bool) {
        guard isSpeaking != value else { return }
        isSpeaking = value
        onSpeakingChanged?(value)
    }

    /// The richest British voice available; Welsh where the device has one.
    static func bestVoice(for language: Language) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let wanted = language == .welsh ? ["cy-GB", "en-GB"] : ["en-GB"]
        for code in wanted {
            let matching = voices.filter { $0.language == code }
            if let best = matching.max(by: { $0.quality.rawValue < $1.quality.rawValue }) { return best }
        }
        return AVSpeechSynthesisVoice(language: "en-GB")
    }

    fileprivate func didFinish(_ utterance: AVSpeechUtterance) {
        guard utterance === current else { return }
        current = nil
        spokenUpTo = caption.count
        finish()
    }

    fileprivate func willSpeak(_ range: NSRange, of utterance: AVSpeechUtterance) {
        guard utterance === current else { return }
        spokenUpTo = range.location + range.length
        lastWordTime = CACurrentMediaTime()
    }
}

extension Voice: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.didFinish(utterance) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.didFinish(utterance) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        Task { @MainActor in self.willSpeak(characterRange, of: utterance) }
    }
}
