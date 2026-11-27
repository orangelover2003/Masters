import SwiftUI
import QuartzCore

/// The orb is the whole interface. Gold while Tideline speaks, seafoam while the person talks,
/// soft blue at rest. Tapping it is the only action that is ever required.
struct OrbView: View {
    enum Mood: Equatable { case resting, speaking, listening, thinking }

    var mood: Mood
    var size: CGFloat
    /// Read every frame: how lively the light should be right now (0…1).
    var energy: () -> Float
    var action: () -> Void
    var label: String

    @State private var blend = TintBlend(Self.tint(for: .resting))
    @State private var start = Date()

    var body: some View {
        Button(action: action) {
            TimelineView(.animation) { timeline in
                let now = timeline.date
                let t = Float(now.timeIntervalSince(start))
                let tint = blend.value(at: now)
                let e = liveliness(at: t)
                ZStack {
                    if mood == .listening { ripples(t) }
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: size * 1.7, height: size * 1.7)
                        .colorEffect(ShaderLibrary.tidelineOrb(
                            .float2(Float(size * 1.7), Float(size * 1.7)),
                            .float(t),
                            .color(Color(rgb: tint)),
                            .float(e)))
                }
                .frame(width: size * 1.7, height: size * 1.7)
            }
            .contentShape(Circle().scale(0.62))
        }
        .buttonStyle(OrbPressStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        .onChange(of: mood) { _, new in blend.retarget(Self.tint(for: new)) }
        .onAppear { blend.retarget(Self.tint(for: mood), duration: 0.01) }
    }

    private func liveliness(at t: Float) -> Float {
        switch mood {
        case .resting: return 0.12 + 0.06 * sin(t * 0.9)
        case .thinking: return 0.25 + 0.2 * (0.5 + 0.5 * sin(t * 3.2))
        case .speaking, .listening: return min(1, 0.15 + energy() * 0.85)
        }
    }

    private func ripples(_ t: Float) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                let phase = CGFloat((Double(t) * 0.33 + Double(i) / 3).truncatingRemainder(dividingBy: 1))
                Circle()
                    .stroke(Palette.seafoam.opacity(0.55 * (1 - phase)), lineWidth: 2.5 - phase * 1.5)
                    .frame(width: size * (0.95 + phase * 0.75), height: size * (0.95 + phase * 0.75))
            }
        }
    }

    static func tint(for mood: Mood) -> SIMD3<Double> {
        switch mood {
        case .speaking: return [1.0, 0.78, 0.42]
        case .listening: return [0.50, 0.96, 0.84]
        case .thinking: return [0.66, 0.74, 1.0]
        case .resting: return [0.56, 0.70, 1.0]
        }
    }
}

/// Eases the orb's colour from one mood to the next, frame by frame.
final class TintBlend {
    private var from: SIMD3<Double>
    private var to: SIMD3<Double>
    private var changed = Date.distantPast
    private var duration: TimeInterval = 1.1

    init(_ start: SIMD3<Double>) { from = start; to = start }

    func value(at date: Date) -> SIMD3<Double> {
        let raw = min(1, max(0, date.timeIntervalSince(changed) / duration))
        let k = raw * raw * (3 - 2 * raw)
        return from + (to - from) * k
    }

    func retarget(_ target: SIMD3<Double>, duration: TimeInterval = 1.1) {
        from = value(at: Date())
        to = target
        changed = Date()
        self.duration = duration
    }
}

struct OrbPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Twinkling points of light, drawn on the GPU.
struct SparkleField: View {
    @State private var start = Date()
    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                Rectangle()
                    .fill(Color.white)
                    .colorEffect(ShaderLibrary.tidelineSparkle(
                        .float2(Float(geo.size.width), Float(geo.size.height)),
                        .float(Float(timeline.date.timeIntervalSince(start)))))
            }
        }
        .allowsHitTesting(false)
        .blendMode(.screen)
    }
}
