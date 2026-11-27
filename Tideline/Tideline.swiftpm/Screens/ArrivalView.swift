import SwiftUI

/// What the storyteller sees on day one: their name, today's day and place, a glowing light, and one question.
struct ArrivalView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var appeared = false

    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let l = model.language
        let bottle = model.journal.pendingBottle
        ZStack {
            Scrim(top: 0.5, bottom: 0.85)
            VStack(spacing: 0) {
                StorytellerChrome {
                    if model.journal.totalLanterns > 0 {
                        ChapterBadge(title: l.pick("\(model.journal.totalLanterns) lanterns glowing", "\(model.journal.totalLanterns) llusern yn disgleirio"),
                                     island: l.pick("Your voyage so far", "Eich mordaith hyd yma"))
                    }
                }
                Spacer(minLength: 10)

                VStack(spacing: wide ? 18 : 12) {
                    Text("\(Orientation.salutation(l)), \(model.journal.firstName).")
                        .font(TFont.chapter(wide ? 56 : 40))
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.5), radius: 16)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 14)

                    OrbView(mood: model.ambientMood, size: wide ? 210 : 160, energy: model.orbEnergy,
                            action: orbTapped,
                            label: bottle != nil ? l.pick("Open the message in a bottle", "Agor y neges mewn potel") : l.pick("Set sail", "Hwylio"))
                        .padding(.vertical, wide ? -24 : -16)

                    if model.journal.needsWeeklyConsent && !model.consentPaused {
                        weeklyConsent(l)
                    } else if model.consentPaused {
                        Text(l.pick("That's alright. Nothing new will be kept until you're ready. Your stories are safe.",
                                    "Mae hynny'n iawn. Fydd dim byd newydd yn cael ei gadw nes byddwch chi'n barod."))
                            .font(TFont.question(wide ? 30 : 24)).foregroundStyle(Palette.ink).multilineTextAlignment(.center)
                        GlassButton(title: l.pick("I'm ready now", "Rwy'n barod nawr"), symbol: "checkmark") { model.confirmWeeklyConsent(true) }
                    } else if let bottle {
                        VStack(spacing: 10) {
                            Text(l.pick("A message in a bottle has washed ashore, from \(bottle.from).",
                                        "Mae neges mewn potel wedi golchi i'r lan, gan \(bottle.from)."))
                                .font(TFont.question(wide ? 34 : 26))
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.center)
                            GlassButton(title: l.pick("Open the message", "Agor y neges"), symbol: "envelope.open.fill", prominent: true) { model.openBottle() }
                            GlassButton(title: l.pick("Choose a shore instead", "Dewis glan arall"), symbol: "map.fill") { model.openChart() }
                        }
                    } else {
                        CaptionText(text: model.voice.caption.isEmpty ? model.arrivalQuestion : model.voice.caption,
                                    spokenUpTo: model.voice.spokenUpTo, isBeingSpoken: model.voice.isSpeaking,
                                    size: wide ? 36 : 28)
                            .frame(maxWidth: 760)
                        GlassButton(title: l.pick("Set sail", "Hwylio"), symbol: "sailboat.fill", prominent: true) { model.openChart() }
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, Metrics.gutter)

                Spacer(minLength: 16)
                HarbourBar()
                    .padding(.horizontal, Metrics.gutter)
                    .padding(.bottom, 18)
            }
        }
        .onAppear {
            model.arrive()
            withAnimation(.easeOut(duration: 1.6).delay(0.3)) { appeared = true }
        }
    }

    private func orbTapped() {
        if model.journal.pendingBottle != nil { model.openBottle() } else { model.openChart() }
    }

    private func weeklyConsent(_ l: Language) -> some View {
        VStack(spacing: 14) {
            Text(l.pick("Is it still alright for Tideline to keep your stories safe for your family?",
                        "Ydy hi'n dal yn iawn i Tideline gadw eich straeon yn ddiogel i'ch teulu?"))
                .font(TFont.question(wide ? 34 : 26))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 760)
            HStack(spacing: 12) {
                GlassButton(title: l.pick("Yes, that's fine", "Ydy, mae hynny'n iawn"), symbol: "checkmark", prominent: true) { model.confirmWeeklyConsent(true) }
                GlassButton(title: l.pick("I'd like a pause", "Hoffwn i saib"), symbol: "pause.fill") { model.confirmWeeklyConsent(false) }
            }
        }
        .onAppear {
            Task { await model.voice.say(l.pick("Is it still alright for Tideline to keep your stories safe for your family?",
                                                "Ydy hi'n dal yn iawn i Tideline gadw eich straeon yn ddiogel i'ch teulu?")) }
        }
    }
}
