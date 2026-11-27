# Tideline (iOS)

A voice-led companion that walks an older person through their whole life, one gentle question at a time, and turns what they say into a book their family keeps. A life is drawn as a voyage across a sea chart: each chapter is an island, each story lights a lantern, and the last island is a lighthouse.

This is a native SwiftUI + SceneKit app (iPad first, works on iPhone), built from the *Tideline — product plan*.

## Running it on an iPad (no Mac needed)

1. Install **Swift Playgrounds** from the App Store (free). Your iPad needs iPadOS 17 or later.
2. Get the `Tideline.swiftpm` folder into the Files app (download the repo as a ZIP and tap it to unzip, or save the zip shared with you).
3. Tap `Tideline.swiftpm` — it opens in Swift Playgrounds. Press **Run** (▶︎), and allow the microphone and speech recognition when asked.
4. Tap **Try a sample voyage**.

In Swift Playgrounds the orb is drawn with SwiftUI rather than the Metal shader (Playgrounds can't compile `.metal` files); everything else is the same.

## Running it on a Mac

1. Open `Tideline/Tideline.xcodeproj` in **Xcode 16 or later**.
2. Choose an iPad simulator (or your own device) and press **Run**. For a device, pick your team under *Signing & Capabilities*.
3. On the welcome screen, tap **Try a sample voyage** to explore Glenys's life straight away: four islands glow, the Lighthouse is open, and a message in a bottle from her daughter is waiting. Or tap **Begin setting up** to start fresh.

Speech recognition and the microphone need a real device or a simulator with a working mic. Typing is always available.

## What's in the app

| Part of the plan | Where it lives |
|---|---|
| The living 3D sea at dusk: procedural low-poly islands, shader-driven waves, sky panorama, moon, bloom, drifting motes | `World/` (`WorldScene`, `Ocean`, `Props`) |
| Eight islands, five lanterns each, golden coastlines, the Lighthouse opening after four islands | `Model/Islands.swift`, `WorldScene.refresh` |
| The orb: gold while Tideline speaks, seafoam while the person talks, soft blue at rest | `UI/Orb.metal`, `UI/OrbView.swift` |
| A tide: about ten minutes, 3–5 questions, a natural "shall we rest?" ending; keep going is always allowed | `App/TideSession.swift` |
| How Tideline talks: ≤18-word sensory questions, never a test, reflections in their own words, errorless either/or fallback, distress and disclosure handling | `Conversation/Guide.swift`, `Conversation/Understanding.swift` |
| Keepsakes washing up with a chime, the cabinet of shells, the crew (with family photos) | `TideSession.washUp`, `Screens/CabinetViews.swift` |
| Messages in a bottle (a 3D bottle drifts ashore) | `AppModel.openBottle`, `Screens/FamilyCornerView.swift` |
| Chapter read-back, with "Hear my own voice" from the original recordings | `Screens/ChapterReadbackView.swift` |
| Threads across islands, offered as a question | `GentleGuide.opening` |
| The Lighthouse's five questions → the Letter Forward | `Screens/LetterForwardView.swift`, `Book/BookEngine.swift` |
| The Voyage Home: the camera sails past every island reading one line from each chapter | `Screens/VoyageHomeView.swift` |
| Orientation strip on every screen, affectionate chapter titles from their own details | `UI/Components.swift`, `LifeJournal.chapterTitle` |
| The Book (typeset PDF), the Letter, and a one-page "About me" for carers | `Book/BookEngine.swift` |
| "Just for me" stories kept out of the family book | `Screens/BookView.swift` |
| Weekly plain-words consent; "never asks about money" on setup | `Screens/WelcomeFlow.swift`, `ArrivalView` |
| Distress pattern note (3 in a week) and harm-disclosure note for the family contact; Samaritans and Dementia Connect one tap away | `FamilyCornerView`, `SupportView` |
| English and Welsh, following the person if they switch mid-story | `Language.pick`, `Understanding.looksWelsh` |

### Accessibility choices
Atkinson Hyperlegible throughout, questions at 28–38pt, nothing under 16pt; italic serif for chapter titles; 56–60pt targets; no swipes, long-presses or hidden menus; every spoken line is on screen (captions glow word by word and can't be turned off); speech at 0.85× with adjustable pace; a 3–5 s quiet before a turn ends; no timers, streaks, scores or red badges anywhere.

### Conversation engine
By default everything runs **on the device**: a rule-based guide that follows the plan's conversation rules and uses Apple's on-device speech recognition and NaturalLanguage tagging. In *For family → How Tideline talks*, a family can opt in to letting **Claude** (`claude-opus-5-5`) guide follow-up questions using their own API key (stored in the Keychain). The safety rules (distress, disclosure) always stay on the device.

### Privacy
Stories, recordings and photos are stored in Application Support with iOS complete file protection. Nothing is sent anywhere unless the family turns on Claude. *For family → Erase everything* is one tap (with a confirmation).

## Not yet built (by design or for later)
- Payments and the Plus/Family tiers — the plan keeps all billing in the family account, so nothing is sold inside the storyteller's app.
- A server, family web reader and multi-device sync; the printed hardback and print-on-demand.
- Care-home kiosk mode (use iOS Guided Access for now) and staff view.
- Welsh speech: iOS has no Welsh recogniser, so Welsh speakers are heard by the English recogniser or can type; Welsh text-to-speech falls back to an English voice where no Welsh voice is installed.
- **The Welsh wording is a careful draft and should be reviewed by a first-language Welsh speaker before co-design sessions.**

## Assets
- Sky panorama, app icon and all sounds (chimes, bottle, sea) were generated procedurally for this project.
- Atkinson Hyperlegible © Braille Institute, SIL Open Font License (`Resources/Fonts/OFL-LICENSE.txt`). It has no ŵ/ŷ glyphs, so iOS falls back to the system font for those letters.

## Project layout
```
Tideline/
  Tideline.xcodeproj        Xcode 16 project (folder-synchronised: new files are picked up automatically)
  Info.plist                Launch screen colour
  Tideline.swiftpm/          The app itself: a Swift Playgrounds package, also used by the Xcode project
    Package.swift
    TidelineApp.swift
    App/            AppModel (screens & flow), TideSession (one conversation)
    Model/          Islands, LifeJournal & storage, the sample voyage
    Conversation/   GentleGuide, Understanding & KeepsakeFinder, optional ClaudeGuide
    Audio/          Voice (TTS), Listener (speech recognition + recordings), SoundBoard
    World/          The SceneKit world: ocean shader, islands, props, camera, SwiftUI bridge
    UI/             The orb shader, shared components
    Screens/        Every screen and sheet
    Book/           Chapter text, Letter Forward, PDF typesetting
    Resources/      Fonts, sounds, sky panorama
```
