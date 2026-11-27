import SwiftUI

/// The conversation. The orb glows gold as Tideline asks, and seafoam as the person talks.
struct TideView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var session: TideSession
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var typed = ""
    @FocusState private var typing: Bool

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = session.language
        ZStack {
            Scrim(top: 0.5, bottom: 0.9)

            VStack(spacing: 0) {
                StorytellerChrome {
                    ChapterBadge(title: model.journal.chapterTitle(for: session.island), island: session.island.name(l))
                }
                Spacer(minLength: 8)

                OrbView(mood: mood, size: wide ? 200 : 150, energy: energy, action: { session.orbTapped() }, label: orbLabel(l))
                    .padding(.vertical, wide ? -30 : -22)

                Text(orbHint(l))
                    .font(TFont.body(wide ? 19 : 17))
                    .foregroundStyle(mood == .listening ? Palette.seafoam : Palette.mist)
                    .animation(.easeInOut, value: session.phase)
                    .padding(.bottom, wide ? 18 : 10)

                VStack(spacing: wide ? 16 : 12) {
                    if let reflection = session.reflection {
                        Text(reflection)
                            .font(TFont.chapter(wide ? 26 : 21))
                            .foregroundStyle(Palette.gold.opacity(0.95))
                            .multilineTextAlignment(.center)
                            .shadow(color: .black.opacity(0.5), radius: 10)
                            .transition(.opacity)
                            .id(reflection)
                    }
                    CaptionText(text: session.question,
                                spokenUpTo: model.voice.caption == session.question ? model.voice.spokenUpTo : session.question.count,
                                isBeingSpoken: model.voice.isSpeaking && model.voice.caption == session.question,
                                size: wide ? 38 : 28)
                        .id(session.question)
                        .transition(.opacity.combined(with: .offset(y: 12)))

                    answerArea(l)
                }
                .frame(maxWidth: 860)
                .padding(.horizontal, Metrics.gutter)
                .animation(.easeInOut(duration: 0.6), value: session.question)
                .animation(.easeInOut(duration: 0.6), value: session.reflection)

                Spacer(minLength: 12)

                if !session.keepsakes.isEmpty { shellTray }

                controls(l)
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 16)
            }

            if let k = session.arrivingKeepsake {
                VStack {
                    Spacer()
                    KeepsakeToast(keepsake: k, language: l)
                        .padding(.bottom, wide ? 170 : 210)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(k.id)
                .allowsHitTesting(false)
            }
        }
        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: session.arrivingKeepsake?.id)
    }

    // MARK: State

    private var mood: OrbView.Mood {
        switch session.phase {
        case .speaking: return .speaking
        case .listening: return .listening
        case .thinking, .arriving: return .thinking
        default: return .resting
        }
    }

    private func energy() -> Float {
        switch session.phase {
        case .listening: return model.listener.level
        case .speaking: return model.orbEnergy()
        default: return 0
        }
    }

    private func orbLabel(_ l: Language) -> String {
        switch session.phase {
        case .speaking: return l.pick("Tideline is speaking. Tap to answer now.", "Mae Tideline yn siarad. Tapiwch i ateb nawr.")
        case .listening: return l.pick("Listening. Tap when you've finished.", "Yn gwrando. Tapiwch pan fyddwch chi wedi gorffen.")
        case .offeringRest: return l.pick("Keep going", "Dal ati")
        default: return l.pick("Tap to talk", "Tapiwch i siarad")
        }
    }

    private func orbHint(_ l: Language) -> String {
        switch session.phase {
        case .speaking: return " "
        case .listening: return l.pick("I'm listening. Take all the time you like.", "Rwy'n gwrando. Cymerwch eich amser.")
        case .thinking, .arriving: return " "
        case .waiting: return l.pick("Tap the light when you'd like to talk.", "Tapiwch y golau pan hoffech chi siarad.")
        case .typing: return l.pick("Write it however it comes.", "Ysgrifennwch fel y daw.")
        case .offeringRest: return " "
        case .ended: return " "
        }
    }

    // MARK: Answer

    @ViewBuilder private func answerArea(_ l: Language) -> some View {
        if session.phase == .listening && !model.listener.transcript.isEmpty {
            Text(model.listener.transcript)
                .font(TFont.italic(wide ? 26 : 21))
                .foregroundStyle(Palette.seafoam)
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .truncationMode(.head)
                .padding(.horizontal, 22).padding(.vertical, 14)
                .background(GlassBackground(corner: 22))
                .transition(.opacity)
        } else if session.phase == .thinking && !session.lastAnswer.isEmpty {
            Text(session.lastAnswer)
                .font(TFont.italic(wide ? 22 : 19))
                .foregroundStyle(Palette.seafoam.opacity(0.8))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .truncationMode(.head)
        } else if session.phase == .typing {
            VStack(spacing: 12) {
                TextField("", text: $typed, prompt: Text(l.pick("Your words…", "Eich geiriau…")).foregroundColor(Palette.faint), axis: .vertical)
                    .font(TFont.body(wide ? 26 : 22))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(3...7)
                    .focused($typing)
                    .padding(18)
                    .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.08)))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Palette.seafoam.opacity(0.5)))
                HStack(spacing: 12) {
                    GlassButton(title: l.pick("Use my voice", "Defnyddio fy llais"), symbol: "mic.fill") {
                        typing = false
                        typed = ""
                        session.cancelTyping()
                        session.orbTapped()
                    }
                    GlassButton(title: l.pick("That's my answer", "Dyna fy ateb"), symbol: "arrow.up.circle.fill", prominent: true) {
                        let text = typed
                        typed = ""
                        typing = false
                        session.submitTyped(text)
                    }
                    .disabled(typed.trimmed.isEmpty)
                    .opacity(typed.trimmed.isEmpty ? 0.5 : 1)
                }
            }
            .onAppear { typing = true }
        } else if session.phase == .offeringRest {
            HStack(spacing: 14) {
                GlassButton(title: l.pick("Rest now", "Gorffwys nawr"), symbol: "moon.stars.fill", prominent: true) { session.rest() }
                GlassButton(title: l.pick("Keep going", "Dal ati"), symbol: "sailboat.fill") { session.keepGoing() }
            }
            .padding(.top, 6)
        }
    }

    private var shellTray: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(session.keepsakes) { k in
                    VStack(spacing: 4) {
                        ShellView(kind: k.kind, size: wide ? 46 : 38)
                        Text(k.name)
                            .font(TFont.body(16))
                            .foregroundStyle(Palette.mist)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: 130)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, Metrics.gutter)
        }
        .frame(height: wide ? 84 : 72)
        .padding(.bottom, 8)
        .animation(.spring(response: 0.6, dampingFraction: 0.7), value: session.keepsakes.count)
    }

    private func controls(_ l: Language) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                talkControls(l)
                Spacer(minLength: 0)
                careControls(l)
            }
            VStack(spacing: 10) {
                HStack(spacing: 10) { talkControls(l) }
                HStack(spacing: 10) { careControls(l) }
            }
        }
    }

    @ViewBuilder private func talkControls(_ l: Language) -> some View {
        if session.phase != .typing {
            GlassButton(title: l.pick("Type instead", "Teipio"), symbol: "keyboard") { session.startTyping() }
        }
        GlassButton(title: l.pick("Say that again", "Dweud eto"), symbol: "arrow.counterclockwise") { session.repeatQuestion() }
    }

    @ViewBuilder private func careControls(_ l: Language) -> some View {
        GlassButton(title: l.pick("Help", "Help"), symbol: "heart.fill") { model.sheet = .support }
        if session.phase != .offeringRest {
            GlassButton(title: l.pick("Finish for today", "Gorffen am heddiw"), symbol: "moon.stars.fill") { session.rest() }
        }
    }
}
