import AVFoundation
import Speech

struct Heard {
    var text: String
    /// The original recording, kept for the voice archive.
    var recording: String?
    /// Recognition wasn't confident; the words are shown as heard, never guessed at.
    var uncertain: Bool
}

/// Listens patiently. A turn ends only after a long quiet (3–5 seconds), or when the light is tapped.
@MainActor
final class Listener: ObservableObject {
    enum Permission { case unknown, granted, denied }

    @Published private(set) var transcript = ""
    @Published private(set) var isListening = false
    @Published private(set) var permission: Permission = .unknown

    /// Microphone level 0…1, read by the orb every frame.
    private(set) var level: Float = 0
    var pause: TimeInterval = 3.5

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var continuation: CheckedContinuation<Heard, Never>?
    private var silenceTimer: Timer?
    private var recordingName: String?
    private var lowConfidence = false
    private var session = 0

    init() {
        if SFSpeechRecognizer.authorizationStatus() == .authorized && AVAudioApplication.shared.recordPermission == .granted {
            permission = .granted
        } else if SFSpeechRecognizer.authorizationStatus() == .denied || AVAudioApplication.shared.recordPermission == .denied {
            permission = .denied
        }
    }

    @discardableResult
    func ensurePermission() async -> Bool {
        if permission == .granted { return true }
        let speech: Bool = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { status in c.resume(returning: status == .authorized) }
        }
        let mic = await AVAudioApplication.requestRecordPermission()
        permission = (speech && mic) ? .granted : .denied
        return permission == .granted
    }

    /// Listens until the storyteller has finished. Returns an empty text if nothing was heard.
    func listen(language: Language, keepRecording: Bool) async -> Heard {
        guard permission == .granted else { return Heard(text: "", recording: nil, uncertain: false) }
        tearDown()
        session += 1
        let mySession = session
        transcript = ""
        lowConfidence = false
        recordingName = nil

        let recognizer = SFSpeechRecognizer(locale: language.speechLocale) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-GB"))
        guard let recognizer, recognizer.isAvailable else { return Heard(text: "", recording: nil, uncertain: false) }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        request.taskHint = .dictation
        // Keep stories on the device wherever the device can do it.
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return Heard(text: "", recording: nil, uncertain: false) }

        var file: AVAudioFile?
        if keepRecording {
            let name = UUID().uuidString + ".caf"
            file = try? AVAudioFile(forWriting: JournalStore.recordingURL(name), settings: format.settings)
            if file != nil { recordingName = name }
        }

        let sink: @Sendable (Float) -> Void = { [weak self] value in
            Task { @MainActor in self?.level = value }
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(request: request, file: file, sink: sink))

        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            return Heard(text: "", recording: nil, uncertain: false)
        }

        task = recognizer.recognitionTask(with: request, resultHandler: Self.resultHandler(owner: self, session: mySession))
        isListening = true

        return await withCheckedContinuation { (c: CheckedContinuation<Heard, Never>) in
            continuation = c
        }
    }

    /// The light was tapped: they've finished.
    func finishNow() { complete(session) }

    func cancel() {
        transcript = ""
        complete(session)
    }

    // MARK: Internals

    private func handle(text: String?, isFinal: Bool, confidence: Float, failed: Bool, session s: Int) {
        guard s == session, isListening else { return }
        if let text, !text.trimmed.isEmpty {
            transcript = text
            restartSilenceTimer()
        }
        if isFinal && confidence > 0 && confidence < 0.45 { lowConfidence = true }
        if isFinal || failed { complete(s) }
    }

    private func restartSilenceTimer() {
        silenceTimer?.invalidate()
        let s = session
        silenceTimer = Timer.scheduledTimer(withTimeInterval: pause, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.complete(s) }
        }
    }

    private func complete(_ s: Int) {
        guard s == session, isListening else { return }
        session += 1
        let text = transcript.trimmed
        tearDown()
        var recording = recordingName
        if text.isEmpty, let name = recording {
            try? FileManager.default.removeItem(at: JournalStore.recordingURL(name))
            recording = nil
        }
        let c = continuation
        continuation = nil
        c?.resume(returning: Heard(text: text, recording: recording, uncertain: lowConfidence))
    }

    private func tearDown() {
        silenceTimer?.invalidate()
        silenceTimer = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        isListening = false
        level = 0
    }

    private nonisolated static func tapBlock(request: SFSpeechAudioBufferRecognitionRequest, file: AVAudioFile?, sink: @escaping @Sendable (Float) -> Void) -> AVAudioNodeTapBlock {
        return { buffer, _ in
            request.append(buffer)
            try? file?.write(from: buffer)
            guard let samples = buffer.floatChannelData?[0] else { return }
            let count = Int(buffer.frameLength)
            guard count > 0 else { return }
            var sum: Float = 0
            var i = 0
            while i < count { sum += samples[i] * samples[i]; i += 4 }
            let rms = (sum / Float(max(1, count / 4))).squareRoot()
            sink(min(1, rms * 14))
        }
    }

    private nonisolated static func resultHandler(owner: Listener, session: Int) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        return { [weak owner] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let segments = result?.bestTranscription.segments ?? []
            let confidence = segments.isEmpty ? 0 : segments.map(\.confidence).reduce(0, +) / Float(segments.count)
            let failed = error != nil
            Task { @MainActor in
                owner?.handle(text: text, isFinal: isFinal, confidence: confidence, failed: failed, session: session)
            }
        }
    }
}
