import SwiftUI
import QuartzCore
import Metal

/// True when the Metal shaders were compiled into the app (an Xcode build).
/// Swift Playgrounds can't compile .metal files, so there we draw the light with SwiftUI instead.
enum GPUShaders {
    static let available: Bool = {
        guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary() else { return false }
        return library.functionNames.contains("tidelineOrb")
    }()
}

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
                    if GPUShaders.available {
                        Rectangle()
                            .fill(Color.white)
                            .frame(width: size * 1.7, height: size * 1.7)
                            .colorEffect(ShaderLibrary.tidelineOrb(
                                .float2(Float(size * 1.7), Float(size * 1.7)),
                                .float(t),
                                .color(Color(rgb: tint)),
                                .float(e)))
                    } else {
                        SoftOrb(tint: Color(rgb: tint), time: Double(t), energy: Double(e), size: size)
                    }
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
                let t = timeline.date.timeIntervalSince(start)
                if GPUShaders.available {
                    Rectangle()
                        .fill(Color.white)
                        .colorEffect(ShaderLibrary.tidelineSparkle(
                            .float2(Float(geo.size.width), Float(geo.size.height)),
                            .float(Float(t))))
                } else {
                    Canvas { context, size in
                        var rng = SeededRandom(7)
                        let count = Int(size.width * size.height / 9000)
                        for _ in 0..<count {
                            let x = CGFloat(rng.next()) * size.width
                            let y = CGFloat(rng.next()) * size.height
                            let speed = 0.8 + Double(rng.next()) * 1.6
                            let phase = Double(rng.next()) * 40
                            let twinkle = 0.5 + 0.5 * sin(t * speed + phase)
                            let r = 1.0 + CGFloat(rng.next()) * 1.6
                            context.opacity = twinkle * 0.9
                            context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                         with: .color(Color(red: 1, green: 0.88, blue: 0.66)))
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .blendMode(.screen)
    }
}

/// The orb drawn with SwiftUI alone: a glowing sphere with slow currents turning inside it.
struct SoftOrb: View {
    var tint: Color
    var time: Double
    var energy: Double
    var size: CGFloat

    var body: some View {
        let breathe = 1 + 0.03 * sin(time * 1.1) + energy * 0.09
        let diameter = size * 1.12 * breathe
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [tint.opacity(0.55 + energy * 0.25), tint.opacity(0)],
                                     center: .center, startRadius: diameter * 0.35, endRadius: diameter * 0.95))
                .frame(width: size * 1.7, height: size * 1.7)
            Circle()
                .fill(AngularGradient(colors: [tint, .white.opacity(0.9), tint.opacity(0.75), tint, .white.opacity(0.7), tint],
                                      center: .center, angle: .degrees(time * 18)))
                .frame(width: diameter, height: diameter)
                .blur(radius: size * 0.05)
            Circle()
                .fill(AngularGradient(colors: [.clear, tint.opacity(0.6), .clear, .white.opacity(0.35), .clear],
                                      center: .center, angle: .degrees(-time * 27)))
                .frame(width: diameter * 0.86, height: diameter * 0.86)
                .blur(radius: size * 0.08)
                .blendMode(.plusLighter)
            Circle()
                .fill(RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0.35), tint.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: diameter * 0.42))
                .frame(width: diameter, height: diameter)
            Circle()
                .fill(RadialGradient(colors: [.white.opacity(0.55), .clear], center: UnitPoint(x: 0.33, y: 0.28),
                                     startRadius: 0, endRadius: diameter * 0.22))
                .frame(width: diameter, height: diameter)
            Circle()
                .strokeBorder(tint.opacity(0.55), lineWidth: size * 0.02)
                .frame(width: diameter, height: diameter)
                .blur(radius: size * 0.02)
        }
        .compositingGroup()
        .frame(width: size * 1.7, height: size * 1.7)
    }
}
