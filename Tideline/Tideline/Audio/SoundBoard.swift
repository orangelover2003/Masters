import AVFoundation

/// A soft chime for keepsakes and lanterns, and the sea underneath. No music under speech.
@MainActor
final class SoundBoard {
    enum Cue: String, CaseIterable { case lantern, keepsake, island, bottle, tap }

    private var players: [Cue: AVAudioPlayer] = [:]
    private var sea: AVAudioPlayer?
    private var ducked = false

    var seaEnabled = true { didSet { refreshSea(fade: 1.5) } }

    init() {
        Self.configureSession()
        for cue in Cue.allCases {
            if let url = Bundle.main.url(forResource: cue.rawValue, withExtension: "wav"),
               let p = try? AVAudioPlayer(contentsOf: url) {
                p.prepareToPlay()
                players[cue] = p
            }
        }
        if let url = Bundle.main.url(forResource: "sea", withExtension: "wav"), let p = try? AVAudioPlayer(contentsOf: url) {
            p.numberOfLoops = -1
            p.volume = 0
            p.prepareToPlay()
            sea = p
        }
    }

    static func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
        try? session.setActive(true)
    }

    func play(_ cue: Cue, volume: Float = 0.65) {
        guard let p = players[cue] else { return }
        p.currentTime = 0
        p.volume = volume
        p.play()
    }

    func startSea() {
        guard let sea else { return }
        if !sea.isPlaying { sea.play() }
        refreshSea(fade: 3)
    }

    /// The sea quietens while anyone is speaking.
    func duck(_ value: Bool) {
        guard ducked != value else { return }
        ducked = value
        refreshSea(fade: value ? 0.6 : 2.0)
    }

    private func refreshSea(fade: TimeInterval) {
        guard let sea else { return }
        let target: Float = seaEnabled ? (ducked ? 0.05 : 0.22) : 0
        sea.setVolume(target, fadeDuration: fade)
    }
}
