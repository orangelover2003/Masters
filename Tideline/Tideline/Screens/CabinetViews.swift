import SwiftUI
import PhotosUI

/// Shared frame for the full-screen pages: dusk background, orientation strip, and a clear way back.
struct SheetScaffold<Content: View>: View {
    @EnvironmentObject var model: AppModel
    var title: String
    var subtitle: String?
    @ViewBuilder var content: () -> Content
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.dusk, Palette.deepSea, Palette.abyss], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            RadialGradient(colors: [Palette.ember.opacity(0.18), .clear], center: .bottom, startRadius: 10, endRadius: 700)
                .ignoresSafeArea()
            SparkleField().ignoresSafeArea().opacity(0.5)
            VStack(spacing: 0) {
                PageHeader(language: model.language, place: model.journal.place,
                           backTitle: model.language.pick("Back to the sea", "Yn ôl i'r môr")) { model.sheet = nil }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.top, 12)
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text(title)
                            .font(TFont.chapter(sizeClass == .regular ? 50 : 36))
                            .foregroundStyle(Palette.ink)
                        if let subtitle {
                            Text(subtitle)
                                .font(TFont.body(sizeClass == .regular ? 22 : 19))
                                .foregroundStyle(Palette.mist)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        content()
                    }
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.vertical, 24)
                    .frame(maxWidth: 1040)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Keepsakes

/// A cabinet of shells. Each one opens to the sentence it came from.
struct KeepsakeCabinetView: View {
    @EnvironmentObject var model: AppModel
    @State private var selected: Keepsake?
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let l = model.language
        let all = model.journal.keepsakes
        ZStack {
            SheetScaffold(title: l.pick("Your keepsakes", "Eich trysorau"),
                          subtitle: all.isEmpty
                            ? l.pick("Keepsakes wash up as you tell your stories: the people, places, songs and treasures in your own words.",
                                     "Mae trysorau'n golchi i'r lan wrth i chi adrodd eich straeon.")
                            : l.pick("\(all.count) keepsakes, all from your own words. Touch a shell to open it.",
                                     "\(all.count) o drysorau, i gyd o'ch geiriau eich hun. Cyffyrddwch â chragen i'w hagor.")) {
                ForEach(KeepsakeKind.allCases) { kind in
                    let items = all.filter { $0.kind == kind }
                    if !items.isEmpty {
                        Text(kind.label(l))
                            .font(TFont.body(22, bold: true))
                            .foregroundStyle(Palette.gold)
                            .padding(.top, 8)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 170 : 140), spacing: 18)], spacing: 22) {
                            ForEach(items) { k in
                                Button { withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { selected = k } } label: {
                                    VStack(spacing: 10) {
                                        ShellView(kind: k.kind, size: sizeClass == .regular ? 96 : 80)
                                        Text(k.name)
                                            .font(TFont.chapter(sizeClass == .regular ? 22 : 19))
                                            .foregroundStyle(Palette.ink)
                                            .multilineTextAlignment(.center)
                                            .lineLimit(2)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 150)
                                    .padding(.vertical, 12)
                                    .background(GlassBackground(corner: 24))
                                }
                                .buttonStyle(SoftPressStyle())
                                .accessibilityLabel(k.name)
                            }
                        }
                    }
                }
            }
            if let k = selected {
                KeepsakeDetail(keepsake: k) { withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { selected = nil } }
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
    }
}

struct KeepsakeDetail: View {
    @EnvironmentObject var model: AppModel
    var keepsake: Keepsake
    var close: () -> Void
    @State private var flipped = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let l = model.language
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea().onTapGesture(perform: close)
            VStack(spacing: 18) {
                ShellView(kind: keepsake.kind, size: 130)
                Text(keepsake.name)
                    .font(TFont.chapter(sizeClass == .regular ? 44 : 32))
                    .foregroundStyle(Palette.gold)
                    .multilineTextAlignment(.center)
                Text(l.pick("In your words", "Yn eich geiriau chi"))
                    .font(TFont.body(17))
                    .foregroundStyle(Palette.mist)
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(keepsake.sentences, id: \.self) { s in
                            Text("“\(s)”")
                                .font(TFont.serif(sizeClass == .regular ? 26 : 21))
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxHeight: 300)
                Text(keepsake.islands.map { $0.name(l) }.joined(separator: " · "))
                    .font(TFont.body(17))
                    .foregroundStyle(Palette.mist)
                HStack(spacing: 12) {
                    GlassButton(title: l.pick("Read it to me", "Darllenwch e i mi"), symbol: "speaker.wave.2.fill") {
                        Task { for s in keepsake.sentences { await model.voice.say(s) } }
                    }
                    GlassButton(title: l.pick("Close", "Cau"), symbol: "xmark", prominent: true) {
                        model.voice.stop()
                        close()
                    }
                }
            }
            .padding(sizeClass == .regular ? 44 : 26)
            .frame(maxWidth: 720)
            .background(GlassBackground(corner: 36))
            .padding(Metrics.gutter)
            .rotation3DEffect(.degrees(flipped ? 0 : -80), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .opacity(flipped ? 1 : 0)
        }
        .onAppear {
            model.sounds.play(.keepsake, volume: 0.4)
            withAnimation(.spring(response: 0.75, dampingFraction: 0.78)) { flipped = true }
        }
    }
}

// MARK: - Crew

/// Everyone they've mentioned, with a photo if family adds one.
struct CrewView: View {
    @EnvironmentObject var model: AppModel
    @State private var selected: Keepsake?
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let l = model.language
        let crew = model.journal.crew
        ZStack {
            SheetScaffold(title: l.pick("Your crew", "Eich criw"),
                          subtitle: crew.isEmpty
                            ? l.pick("Everyone you mention will gather here.", "Bydd pawb rydych chi'n sôn amdanyn nhw'n casglu yma.")
                            : l.pick("\(crew.count) people have sailed with you so far.", "Mae \(crew.count) o bobl wedi hwylio gyda chi hyd yma.")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 190 : 150), spacing: 18)], spacing: 22) {
                    ForEach(crew) { person in
                        Button { withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { selected = person } } label: {
                            VStack(spacing: 10) {
                                Portrait(keepsake: person, size: sizeClass == .regular ? 120 : 96)
                                Text(person.name)
                                    .font(TFont.chapter(sizeClass == .regular ? 24 : 20))
                                    .foregroundStyle(Palette.ink)
                                    .lineLimit(1)
                                Text(person.islands.map { $0.name(l) }.joined(separator: ", "))
                                    .font(TFont.body(16))
                                    .foregroundStyle(Palette.mist)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 200)
                            .padding(.vertical, 14)
                            .background(GlassBackground(corner: 26))
                        }
                        .buttonStyle(SoftPressStyle())
                    }
                }
            }
            if let person = selected {
                CrewDetail(person: person) { withAnimation { selected = nil } }
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
    }
}

struct Portrait: View {
    @EnvironmentObject var model: AppModel
    var keepsake: Keepsake
    var size: CGFloat

    var body: some View {
        ZStack {
            if let image = model.crewPhoto(for: keepsake) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [KeepsakeKind.person.shellColors.0, KeepsakeKind.person.shellColors.1], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(String(keepsake.name.prefix(1)).uppercased())
                    .font(TFont.chapter(size * 0.45))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Palette.gold.opacity(0.7), lineWidth: 2))
        .shadow(color: Palette.gold.opacity(0.3), radius: 14)
    }
}

struct CrewDetail: View {
    @EnvironmentObject var model: AppModel
    var person: Keepsake
    var close: () -> Void
    @State private var photo: PhotosPickerItem?
    @State private var shown = false

    var body: some View {
        let l = model.language
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea().onTapGesture(perform: close)
            VStack(spacing: 16) {
                Portrait(keepsake: person, size: 170)
                Text(person.name).font(TFont.chapter(40)).foregroundStyle(Palette.gold)
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(person.sentences, id: \.self) { s in
                            Text("“\(s)”").font(TFont.serif(22)).foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxHeight: 260)
                HStack(spacing: 12) {
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label(l.pick("Add a photo (family)", "Ychwanegu llun (teulu)"), systemImage: "photo.fill")
                            .font(TFont.body(19, bold: true))
                            .foregroundStyle(Palette.ink)
                            .padding(.horizontal, 22)
                            .frame(minHeight: Metrics.target)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }
                    GlassButton(title: l.pick("Close", "Cau"), symbol: "xmark", prominent: true, action: close)
                }
            }
            .padding(32)
            .frame(maxWidth: 680)
            .background(GlassBackground(corner: 36))
            .padding(Metrics.gutter)
            .scaleEffect(shown ? 1 : 0.9)
            .opacity(shown ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { shown = true } }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    model.setCrewPhoto(data, for: person)
                }
            }
        }
    }
}
