import SwiftUI
import CoreText

/// The look is a deep sea at dusk: dark blue ground, warm ink, and one glowing light.
enum Palette {
    static let abyss = Color(red: 0.020, green: 0.035, blue: 0.095)
    static let deepSea = Color(red: 0.031, green: 0.063, blue: 0.160)
    static let dusk = Color(red: 0.115, green: 0.110, blue: 0.290)
    static let violet = Color(red: 0.300, green: 0.220, blue: 0.450)
    static let ember = Color(red: 0.960, green: 0.610, blue: 0.470)

    static let gold = Color(red: 1.000, green: 0.808, blue: 0.470)
    static let deepGold = Color(red: 0.930, green: 0.620, blue: 0.260)
    static let seafoam = Color(red: 0.560, green: 0.960, blue: 0.860)
    static let restBlue = Color(red: 0.560, green: 0.720, blue: 1.000)

    static let ink = Color(red: 0.975, green: 0.950, blue: 0.900)
    static let mist = Color(red: 0.975, green: 0.950, blue: 0.900).opacity(0.74)
    static let faint = Color(red: 0.975, green: 0.950, blue: 0.900).opacity(0.5)

    static let paper = Color(red: 0.975, green: 0.950, blue: 0.890)
    static let paperShade = Color(red: 0.925, green: 0.885, blue: 0.800)
    static let paperInk = Color(red: 0.180, green: 0.150, blue: 0.140)
    static let paperRule = Color(red: 0.700, green: 0.560, blue: 0.380)

    static let glass = Color.white.opacity(0.085)
    static let glassEdge = Color.white.opacity(0.16)
}

/// Atkinson Hyperlegible for everything you read; an italic serif for chapter titles.
enum TFont {
    static func body(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "AtkinsonHyperlegible-Bold" : "AtkinsonHyperlegible-Regular", size: size, relativeTo: style)
    }

    static func italic(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("AtkinsonHyperlegible-Italic", size: size, relativeTo: style)
    }

    /// Questions sit at 28–38pt.
    static func question(_ size: CGFloat = 34) -> Font { body(size, relativeTo: .title) }

    /// Chapter titles, in an italic serif for warmth.
    static func chapter(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif).italic()
    }

    static func serif(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func registerBundledFonts() {
        for name in ["AtkinsonHyperlegible-Regular", "AtkinsonHyperlegible-Bold", "AtkinsonHyperlegible-Italic"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func uiFont(_ size: CGFloat, bold: Bool = false) -> UIFont {
        UIFont(name: bold ? "AtkinsonHyperlegible-Bold" : "AtkinsonHyperlegible-Regular", size: size)
            ?? .systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }

    static func uiSerifItalic(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size)
        if let d = base.fontDescriptor.withDesign(.serif)?.withSymbolicTraits(.traitItalic) {
            return UIFont(descriptor: d, size: size)
        }
        return .italicSystemFont(ofSize: size)
    }

    static func uiSerif(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size)
        if let d = base.fontDescriptor.withDesign(.serif) { return UIFont(descriptor: d, size: size) }
        return base
    }
}

enum Metrics {
    /// Every target is 56–60pt.
    static let target: CGFloat = 60
    static let gutter: CGFloat = 24
}

enum Language: String, Codable, CaseIterable, Identifiable {
    case english = "en"
    case welsh = "cy"

    var id: String { rawValue }

    func pick(_ english: String, _ welsh: String) -> String {
        self == .english ? english : welsh
    }

    var nativeName: String { self == .english ? "English" : "Cymraeg" }
    var speechLocale: Locale { Locale(identifier: self == .english ? "en-GB" : "cy-GB") }
    var dateLocale: Locale { Locale(identifier: self == .english ? "en_GB" : "cy_GB") }
}

extension Color {
    init(rgb: SIMD3<Double>) { self.init(red: rgb.x, green: rgb.y, blue: rgb.z) }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var wordCount: Int { split(whereSeparator: { $0.isWhitespace }).count }

    /// "the old tin bath" → "The Old Tin Bath"
    var titleCased: String {
        let small: Set<String> = ["a", "an", "and", "of", "the", "in", "on", "at", "to", "y", "yr", "a'r"]
        return split(separator: " ").enumerated().map { index, word in
            let w = String(word)
            if index > 0 && small.contains(w.lowercased()) { return w.lowercased() }
            return w.prefix(1).uppercased() + w.dropFirst()
        }.joined(separator: " ")
    }

    var capitalisedFirst: String { prefix(1).uppercased() + dropFirst() }
}
