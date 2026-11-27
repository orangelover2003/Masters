import UIKit

/// Chapter write-ups use only what was said. Nothing is reinterpreted, embellished or summarised.
enum BookEngine {

    struct Passage: Identifiable, Hashable {
        var id: UUID
        var storyID: UUID
        var question: String
        var text: String
        var recording: String?
        var uncertain: Bool
    }

    static func passages(_ j: LifeJournal, island: IslandID, includePrivate: Bool) -> [Passage] {
        j.stories(on: island)
            .filter { includePrivate || !$0.justForMe }
            .sorted { ($0.promptIndex ?? 0, $0.date) < ($1.promptIndex ?? 0, $1.date) }
            .flatMap { story in
                story.exchanges.filter { !$0.answer.trimmed.isEmpty }.map {
                    Passage(id: $0.id, storyID: story.id, question: $0.question, text: $0.answer.trimmed, recording: $0.recording, uncertain: $0.uncertain)
                }
            }
    }

    /// One line from a chapter, in their own words, for the Voyage Home.
    static func voyageLine(_ j: LifeJournal, island: IslandID) -> String? {
        let sentences = passages(j, island: island, includePrivate: false).flatMap { Understanding.sentences($0.text) }
        let scored = sentences.filter { $0.wordCount >= 4 && $0.wordCount <= 30 }.map { s -> (String, Int) in
            (s, KeepsakeFinder.find(in: s, language: j.language).count * 10 - abs(s.wordCount - 14))
        }
        return scored.max(by: { $0.1 < $1.1 })?.0 ?? sentences.first
    }

    struct Letter {
        var greeting: String
        var sections: [(heading: String, text: String)]
        var signOff: String
    }

    /// The Lighthouse answers become a letter in the person's own words.
    static func letter(_ j: LifeJournal) -> Letter {
        let l = j.language
        let headings = IslandID.letterHeadings(l)
        let recipient = j.letterRecipient.trimmed
        let greeting = recipient.isEmpty ? l.pick("To those who come after me,", "I'r rhai sy'n dod ar fy ôl,") : l.pick("Dear \(recipient),", "Annwyl \(recipient),")
        var sections: [(heading: String, text: String)] = []
        for index in 0..<IslandID.lanternsPerIsland {
            let words = j.stories(on: .lighthouse).filter { $0.promptIndex == index }.flatMap(\.answers).joined(separator: "\n\n")
            if !words.isEmpty { sections.append((heading: headings[index], text: words)) }
        }
        return Letter(greeting: greeting, sections: sections, signOff: l.pick("With love,\n\(j.storytellerName)", "Gyda chariad,\n\(j.storytellerName)"))
    }

    // MARK: PDFs

    private static let page = CGRect(x: 0, y: 0, width: 420, height: 595) // A5
    private static let margins = UIEdgeInsets(top: 54, left: 48, bottom: 60, right: 48)

    /// The Book: a typeset PDF of every shared chapter, ready for print-on-demand.
    static func makeBook(_ j: LifeJournal) -> URL {
        let l = j.language
        let body = NSMutableAttributedString()
        for island in IslandID.allCases {
            let items = passages(j, island: island, includePrivate: false)
            guard !items.isEmpty else { continue }
            body.append(chapterHeading(j.chapterTitle(for: island), island.name(l), breakBefore: body.length > 0))
            var lastQuestion = ""
            for p in items {
                if p.question != lastQuestion {
                    body.append(NSAttributedString(string: p.question + "\n", attributes: questionStyle))
                    lastQuestion = p.question
                }
                body.append(NSAttributedString(string: p.text + "\n\n", attributes: bodyStyle))
            }
        }
        let title = l.pick("The Voyage of \(j.storytellerName)", "Mordaith \(j.storytellerName)")
        let subtitle = l.pick("Told in \(j.firstName)'s own words", "Yng ngeiriau \(j.firstName) ei hun")
        return render(name: "Tideline Book", cover: (title, subtitle), body: body)
    }

    static func makeLetter(_ j: LifeJournal) -> URL {
        let composed = letter(j)
        let body = NSMutableAttributedString()
        body.append(NSAttributedString(string: composed.greeting + "\n\n", attributes: letterGreetingStyle))
        for section in composed.sections {
            body.append(NSAttributedString(string: section.heading + "\n", attributes: questionStyle))
            body.append(NSAttributedString(string: section.text + "\n\n", attributes: bodyStyle))
        }
        body.append(NSAttributedString(string: composed.signOff, attributes: letterGreetingStyle))
        return render(name: "Letter Forward", cover: nil, body: body)
    }

    /// A one-page "About me" for person-centred care.
    static func makeAboutMe(_ j: LifeJournal) -> URL {
        let l = j.language
        let body = NSMutableAttributedString()
        body.append(chapterHeading(l.pick("About me", "Amdana i"), j.storytellerName, breakBefore: false))
        func list(_ heading: String, _ kinds: [KeepsakeKind], limit: Int = 8) {
            let names = j.keepsakes.filter { kinds.contains($0.kind) }.sorted { $0.sentences.count > $1.sentences.count }.prefix(limit).map(\.name)
            guard !names.isEmpty else { return }
            body.append(NSAttributedString(string: heading + "\n", attributes: questionStyle))
            body.append(NSAttributedString(string: names.joined(separator: " · ") + "\n\n", attributes: bodyStyle))
        }
        list(l.pick("People who matter to me", "Pobl sy'n bwysig i mi"), [.person])
        list(l.pick("Places I know", "Lleoedd rwy'n eu nabod"), [.place])
        list(l.pick("Things I treasure", "Pethau rwy'n eu trysori"), [.thing, .creature])
        list(l.pick("Songs and tastes I love", "Caneuon a blasau rwy'n eu caru"), [.song, .food])
        let lines = IslandID.moments.compactMap { voyageLine(j, island: $0) }.prefix(3)
        if !lines.isEmpty {
            body.append(NSAttributedString(string: l.pick("In my own words", "Yn fy ngeiriau fy hun") + "\n", attributes: questionStyle))
            for line in lines { body.append(NSAttributedString(string: "“\(line)”\n", attributes: bodyStyle)) }
        }
        return render(name: "About Me", cover: nil, body: body)
    }

    // MARK: Typesetting

    private static var bodyStyle: [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 4
        p.paragraphSpacing = 6
        p.hyphenationFactor = 0.3
        return [.font: TFont.uiSerif(12.5), .foregroundColor: UIColor(red: 0.18, green: 0.15, blue: 0.14, alpha: 1), .paragraphStyle: p]
    }

    private static var questionStyle: [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.paragraphSpacingBefore = 6
        p.paragraphSpacing = 4
        return [.font: TFont.uiSerifItalic(10.5), .foregroundColor: UIColor(red: 0.55, green: 0.43, blue: 0.30, alpha: 1), .paragraphStyle: p]
    }

    private static var letterGreetingStyle: [NSAttributedString.Key: Any] {
        [.font: TFont.uiSerifItalic(15), .foregroundColor: UIColor(red: 0.18, green: 0.15, blue: 0.14, alpha: 1)]
    }

    private static func chapterHeading(_ title: String, _ island: String, breakBefore: Bool) -> NSAttributedString {
        let s = NSMutableAttributedString()
        if breakBefore { s.append(NSAttributedString(string: "\u{000C}")) }
        let small = NSMutableParagraphStyle()
        small.alignment = .center
        small.paragraphSpacingBefore = 40
        s.append(NSAttributedString(string: island.uppercased() + "\n", attributes: [.font: TFont.uiFont(9, bold: true), .kern: 2.0, .foregroundColor: UIColor(red: 0.55, green: 0.43, blue: 0.30, alpha: 1), .paragraphStyle: small]))
        let big = NSMutableParagraphStyle()
        big.alignment = .center
        big.paragraphSpacing = 28
        s.append(NSAttributedString(string: title + "\n", attributes: [.font: TFont.uiSerifItalic(24), .foregroundColor: UIColor(red: 0.18, green: 0.15, blue: 0.14, alpha: 1), .paragraphStyle: big]))
        return s
    }

    private static func render(name: String, cover: (String, String)?, body: NSAttributedString) -> URL {
        let url = JournalStore.exportsFolder.appendingPathComponent("\(name).pdf")
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let frame = page.inset(by: margins)
        let data = renderer.pdfData { ctx in
            if let cover {
                ctx.beginPage()
                drawCover(ctx.cgContext, title: cover.0, subtitle: cover.1)
            }
            // Split on form feeds so each chapter starts on a fresh page.
            let chapters = body.string.components(separatedBy: "\u{000C}")
            var location = 0
            for chunk in chapters {
                let range = NSRange(location: location, length: (chunk as NSString).length)
                location += range.length + 1
                guard range.length > 0 else { continue }
                let storage = NSTextStorage(attributedString: body.attributedSubstring(from: range))
                let layout = NSLayoutManager()
                storage.addLayoutManager(layout)
                var drawn = 0
                var pageNumber = 0
                while drawn < layout.numberOfGlyphs || pageNumber == 0 {
                    let container = NSTextContainer(size: frame.size)
                    container.lineFragmentPadding = 0
                    layout.addTextContainer(container)
                    let glyphs = layout.glyphRange(for: container)
                    if glyphs.length == 0 { break }
                    ctx.beginPage()
                    drawPaper(ctx.cgContext)
                    layout.drawBackground(forGlyphRange: glyphs, at: frame.origin)
                    layout.drawGlyphs(forGlyphRange: glyphs, at: frame.origin)
                    drawn = NSMaxRange(glyphs)
                    pageNumber += 1
                }
            }
        }
        try? data.write(to: url, options: .atomic)
        return url
    }

    private static func drawPaper(_ cg: CGContext) {
        cg.setFillColor(UIColor(red: 0.985, green: 0.965, blue: 0.925, alpha: 1).cgColor)
        cg.fill(page)
    }

    private static func drawCover(_ cg: CGContext, title: String, subtitle: String) {
        let colors = [UIColor(red: 0.03, green: 0.06, blue: 0.16, alpha: 1).cgColor,
                      UIColor(red: 0.18, green: 0.15, blue: 0.38, alpha: 1).cgColor,
                      UIColor(red: 0.84, green: 0.55, blue: 0.46, alpha: 1).cgColor] as CFArray
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.6, 1]) {
            cg.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: page.height), options: [])
        }
        let sea = CGRect(x: 0, y: page.height * 0.72, width: page.width, height: page.height * 0.28)
        cg.setFillColor(UIColor(red: 0.04, green: 0.08, blue: 0.2, alpha: 1).cgColor)
        cg.fill(sea)
        let moon = CGRect(x: page.midX - 26, y: page.height * 0.2, width: 52, height: 52)
        cg.setShadow(offset: .zero, blur: 30, color: UIColor(red: 1, green: 0.85, blue: 0.6, alpha: 0.9).cgColor)
        cg.setFillColor(UIColor(red: 1, green: 0.95, blue: 0.85, alpha: 1).cgColor)
        cg.fillEllipse(in: moon)
        cg.setShadow(offset: .zero, blur: 0, color: nil)
        let centred = NSMutableParagraphStyle()
        centred.alignment = .center
        (title as NSString).draw(in: CGRect(x: 36, y: page.height * 0.36, width: page.width - 72, height: 120),
                                 withAttributes: [.font: TFont.uiSerifItalic(30), .foregroundColor: UIColor(red: 0.98, green: 0.95, blue: 0.9, alpha: 1), .paragraphStyle: centred])
        (subtitle as NSString).draw(in: CGRect(x: 36, y: page.height * 0.56, width: page.width - 72, height: 40),
                                    withAttributes: [.font: TFont.uiFont(12), .foregroundColor: UIColor(red: 1, green: 0.85, blue: 0.62, alpha: 1), .paragraphStyle: centred])
        ("Tideline" as NSString).draw(in: CGRect(x: 36, y: page.height - 50, width: page.width - 72, height: 20),
                                      withAttributes: [.font: TFont.uiSerifItalic(11), .foregroundColor: UIColor(white: 1, alpha: 0.6), .paragraphStyle: centred])
    }
}
