import SwiftUI

// MARK: - Orientation strip (top left, on every screen)

/// Day and part of day, date, time and place.
struct OrientationStrip: View {
    var language: Language
    var place: String
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            let now = timeline.date
            let day = DateFormatter.tideline("EEEE", language, date: now)
            let part = Orientation.partName(language, now)
            let date = DateFormatter.tideline("d MMMM y", language, date: now)
            let time = DateFormatter.tideline(language == .english ? "h:mm a" : "HH:mm", language, date: now)
            VStack(alignment: .leading, spacing: 2) {
                Text(language.pick("\(day) \(part)", "\(day), \(part)"))
                    .font(TFont.body(sizeClass == .regular ? 22 : 18, bold: true))
                    .foregroundStyle(Palette.ink)
                Text(place.trimmed.isEmpty ? "\(date) · \(time)" : "\(date) · \(time) · \(place)")
                    .font(TFont.body(sizeClass == .regular ? 18 : 16))
                    .foregroundStyle(Palette.mist)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(GlassBackground(corner: 20))
            .accessibilityElement(children: .combine)
        }
    }
}

/// An affectionate chapter title, in an italic serif.
struct ChapterBadge: View {
    var title: String
    var island: String
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(title)
                .font(TFont.chapter(sizeClass == .regular ? 26 : 20))
                .foregroundStyle(Palette.gold)
                .multilineTextAlignment(.trailing)
            Text(island)
                .font(TFont.body(16))
                .foregroundStyle(Palette.mist)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(GlassBackground(corner: 20))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Glass

struct GlassBackground: View {
    var corner: CGFloat = 24
    var body: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(.ultraThinMaterial)
            .environment(\.colorScheme, .dark)
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(LinearGradient(colors: [Palette.deepSea.opacity(0.55), Palette.abyss.opacity(0.35)], startPoint: .top, endPoint: .bottom)))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}

/// Every target is at least 60pt. No swipes, no long-presses, no hidden menus.
struct GlassButton: View {
    var title: String
    var symbol: String?
    var prominent = false
    var action: () -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            action()
        }) {
            HStack(spacing: 10) {
                if let symbol { Image(systemName: symbol).font(.system(size: 20, weight: .semibold)) }
                Text(title).font(TFont.body(sizeClass == .regular ? 21 : 19, bold: true))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(prominent ? Palette.abyss : Palette.ink)
            .padding(.horizontal, 24)
            .frame(minHeight: Metrics.target)
            .background {
                if prominent {
                    Capsule().fill(LinearGradient(colors: [Palette.gold, Palette.deepGold], startPoint: .top, endPoint: .bottom))
                        .shadow(color: Palette.gold.opacity(0.45), radius: 18, y: 4)
                } else {
                    Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, .dark)
                        .overlay(Capsule().fill(Palette.deepSea.opacity(0.35)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(SoftPressStyle())
    }
}

struct SoftPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.3, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

/// A round 60pt close button for sheets.
struct CloseButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        GlassButton(title: title, symbol: "arrow.uturn.backward", action: action)
    }
}

// MARK: - Captions that can't be turned off

/// The spoken line, glowing word by word as Tideline says it.
struct CaptionText: View {
    var text: String
    var spokenUpTo: Int
    var isBeingSpoken: Bool
    var size: CGFloat

    var body: some View {
        Text(attributed)
            .font(TFont.question(size))
            .multilineTextAlignment(.center)
            .lineSpacing(size * 0.18)
            .shadow(color: .black.opacity(0.55), radius: 12, y: 2)
            .fixedSize(horizontal: false, vertical: true)
            .animation(.easeOut(duration: 0.25), value: spokenUpTo)
            .accessibilityLabel(text)
    }

    private var attributed: AttributedString {
        var a = AttributedString(text)
        a.foregroundColor = Palette.ink
        guard isBeingSpoken else { return a }
        let count = text.count
        let n = max(0, min(spokenUpTo, count))
        if n < count {
            let index = a.index(a.startIndex, offsetByCharacters: n)
            a[index..<a.endIndex].foregroundColor = Palette.ink.opacity(0.42)
        }
        return a
    }
}

// MARK: - Shells for keepsakes

struct ShellShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let hinge = CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.1)
        let radius = min(rect.width * 0.5, rect.height * 0.86)
        let lobes = 7
        let a0 = 198.0, a1 = 342.0
        let step = (a1 - a0) / Double(lobes)
        func point(_ degrees: Double, _ r: CGFloat) -> CGPoint {
            let rad = degrees * .pi / 180
            return CGPoint(x: hinge.x + CGFloat(cos(rad)) * r, y: hinge.y + CGFloat(sin(rad)) * r)
        }
        p.move(to: hinge)
        p.addLine(to: point(a0, radius))
        for i in 0..<lobes {
            let s = a0 + Double(i) * step
            p.addQuadCurve(to: point(s + step, radius), control: point(s + step / 2, radius * 1.1))
        }
        p.closeSubpath()
        let ear = radius * 0.24
        p.move(to: CGPoint(x: hinge.x - ear, y: hinge.y + ear * 0.25))
        p.addLine(to: CGPoint(x: hinge.x + ear, y: hinge.y + ear * 0.25))
        p.addLine(to: CGPoint(x: hinge.x + ear * 0.55, y: hinge.y - ear * 0.55))
        p.addLine(to: CGPoint(x: hinge.x - ear * 0.55, y: hinge.y - ear * 0.55))
        p.closeSubpath()
        return p
    }
}

struct ShellRibs: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let hinge = CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.1)
        let radius = min(rect.width * 0.5, rect.height * 0.86)
        let lobes = 7
        let a0 = 198.0, a1 = 342.0
        let step = (a1 - a0) / Double(lobes)
        for i in 1..<lobes {
            let rad = (a0 + Double(i) * step) * .pi / 180
            p.move(to: CGPoint(x: hinge.x + CGFloat(cos(rad)) * radius * 0.12, y: hinge.y + CGFloat(sin(rad)) * radius * 0.12))
            p.addLine(to: CGPoint(x: hinge.x + CGFloat(cos(rad)) * radius * 0.96, y: hinge.y + CGFloat(sin(rad)) * radius * 0.96))
        }
        return p
    }
}

extension KeepsakeKind {
    var shellColors: (Color, Color) {
        switch self {
        case .person: return (Color(red: 1.0, green: 0.80, blue: 0.78), Color(red: 0.86, green: 0.46, blue: 0.52))
        case .place: return (Color(red: 0.72, green: 0.97, blue: 0.90), Color(red: 0.30, green: 0.66, blue: 0.70))
        case .thing: return (Color(red: 1.0, green: 0.91, blue: 0.66), Color(red: 0.90, green: 0.62, blue: 0.30))
        case .song: return (Color(red: 0.88, green: 0.83, blue: 1.0), Color(red: 0.55, green: 0.47, blue: 0.86))
        case .food: return (Color(red: 1.0, green: 0.86, blue: 0.72), Color(red: 0.93, green: 0.55, blue: 0.42))
        case .creature: return (Color(red: 0.96, green: 0.91, blue: 0.78), Color(red: 0.72, green: 0.60, blue: 0.46))
        }
    }
}

/// A keepsake shell with a slow, three-dimensional sway.
struct ShellView: View {
    var kind: KeepsakeKind
    var size: CGFloat
    var sway = true
    @State private var tilt = false

    var body: some View {
        let colors = kind.shellColors
        ZStack {
            ShellShape()
                .fill(LinearGradient(colors: [colors.0, colors.1], startPoint: .top, endPoint: .bottom))
                .shadow(color: colors.1.opacity(0.6), radius: size * 0.18, y: size * 0.06)
            ShellRibs()
                .stroke(Color.white.opacity(0.45), style: StrokeStyle(lineWidth: max(1, size * 0.022), lineCap: .round))
            ShellShape()
                .fill(RadialGradient(colors: [Color.white.opacity(0.55), .clear], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.5))
                .blendMode(.overlay)
            Image(systemName: kind.symbol)
                .font(.system(size: size * 0.2, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.9))
                .shadow(color: colors.1, radius: 2)
                .offset(y: size * 0.08)
        }
        .frame(width: size, height: size * 0.9)
        .rotation3DEffect(.degrees(tilt ? 9 : -9), axis: (x: 0.3, y: 1, z: 0), perspective: 0.6)
        .onAppear {
            guard sway else { return }
            withAnimation(.easeInOut(duration: Double.random(in: 3.2...4.6)).repeatForever(autoreverses: true)) { tilt = true }
        }
        .accessibilityHidden(true)
    }
}

/// A shell arriving on the shore, with its name and the words it came from.
struct KeepsakeToast: View {
    var keepsake: Keepsake
    var language: Language
    @State private var shown = false

    var body: some View {
        HStack(spacing: 16) {
            ShellView(kind: keepsake.kind, size: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(keepsake.sentences.count > 1
                     ? language.pick("Kept again", "Wedi'i gadw eto")
                     : language.pick("A keepsake washed up", "Mae trysor wedi golchi i'r lan"))
                    .font(TFont.body(16))
                    .foregroundStyle(Palette.mist)
                Text(keepsake.name)
                    .font(TFont.chapter(26))
                    .foregroundStyle(Palette.gold)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(GlassBackground(corner: 26))
        .scaleEffect(shown ? 1 : 0.7)
        .rotation3DEffect(.degrees(shown ? 0 : 35), axis: (x: 1, y: 0, z: 0))
        .opacity(shown ? 1 : 0)
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.62)) { shown = true } }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Scrims and paper

/// Darkens the sea where words sit, so text is always easy to read.
struct Scrim: View {
    var top: Double = 0.55
    var bottom: Double = 0.75
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Palette.abyss.opacity(top), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
            Spacer()
            LinearGradient(colors: [.clear, Palette.abyss.opacity(bottom)], startPoint: .top, endPoint: .bottom)
                .frame(height: 380)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Warm paper for the book, the letter and the chapter read-back.
struct PaperBackground: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(LinearGradient(colors: [Palette.paper, Palette.paperShade], startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(RadialGradient(colors: [.clear, Palette.paperRule.opacity(0.16)], center: .center, startRadius: 200, endRadius: 700))
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Palette.paperRule.opacity(0.25), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.5), radius: 30, y: 16)
    }
}

/// A small ornament between passages.
struct Ornament: View {
    var color: Color = Palette.paperRule
    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(color.opacity(0.5)).frame(width: 40, height: 1)
            Image(systemName: "sparkle").font(.system(size: 12)).foregroundStyle(color)
            Rectangle().fill(color.opacity(0.5)).frame(width: 40, height: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Five lantern dots under an island's name. They only ever fill.
struct LanternDots: View {
    var lit: Int
    var size: CGFloat = 12
    var body: some View {
        HStack(spacing: size * 0.55) {
            ForEach(0..<IslandID.lanternsPerIsland, id: \.self) { i in
                Circle()
                    .fill(i < lit ? Palette.gold : Color.white.opacity(0.18))
                    .frame(width: size, height: size)
                    .shadow(color: i < lit ? Palette.gold.opacity(0.9) : .clear, radius: 5)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The header used on full-screen pages: orientation on the left, the way back on the right.
struct PageHeader: View {
    var language: Language
    var place: String
    var backTitle: String
    var back: () -> Void
    var body: some View {
        HStack(alignment: .top) {
            OrientationStrip(language: language, place: place)
            Spacer(minLength: 12)
            CloseButton(title: backTitle, action: back)
        }
    }
}
