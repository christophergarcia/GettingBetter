<h1 align="center">
  <img src="Screenshots/icon-256.png" width="80" alt=""><br>
  BreathePop
</h1>

<p align="center">A playful, colorful iOS breathwork and grounding app for moments of anxiety or overwhelm. Built with SwiftUI, soft procedural audio, gentle haptics, and zero pressure.</p>

<p align="center">
  <a href="https://cmgarcia.com/breathepop/">Product page</a> ·
  <a href="https://cmgarcia.com/breathepop/#tour">App tour</a> ·
  <a href="https://cmgarcia.com/">Christopher Garcia</a>
</p>

<p align="center">
  <img src="Screenshots/home.png" width="29%" alt="Home screen showing BreatheBuddy, Box Reset and SOS Calm buttons, duration and pace controls, and breath game cards">
  &nbsp;
  <img src="Screenshots/box.png" width="29%" alt="Box Breathing session mid-hold with a glowing orb moving along the top edge and smiling BreatheBuddy">
  &nbsp;
  <img src="Screenshots/sigh.png" width="29%" alt="Cloud Sigh physiological sigh exhale with rosy BreatheBuddy blowing floating bubbles">
</p>

<p align="center">
  <img src="Screenshots/bloom.png" width="29%" alt="Bloom Wave coherent breathing with expanding pastel lotus petals">
  &nbsp;
  <img src="Screenshots/grounding.png" width="29%" alt="5-4-3-2-1 Hunt sensory grounding mini-game with five tappable blue bubbles">
  &nbsp;
  <img src="Screenshots/garden.png" width="29%" alt="Calm Garden showing level progress, calm drops, and unlockable Buddy Wardrobe accessories">
</p>

## Five ways to reset

Every technique pairs an evidence-based calming pattern with its own interactive visual and **Gentle**, **Classic**, or **Deep** pace options (`1m`, `2m`, `3m`, `5m`, or `∞` open flow):

- **Box Breathing (`4·4·4·4`)** — Follow a glowing star-orb around a rounded rainbow square with even inhales, holds, exhales, and rests to steady racing thoughts.
- **Cloud Sigh (`2+1·6`)** — A physiological sigh: a deep inhale, a tiny top-up sip to open the lungs, and a long exhale blowing floating soap bubbles.
- **4-7-8 Lantern (`4·7·8`)** — Expanding concentric sunlit rings and orbiting fireflies during the hold, with a gentle `4·4·6` pace option when longer holds feel uncomfortable.
- **Bloom Wave (`5.5·5.5`)** — Coherent breathing with no breath holds, driven by an eight-petal pastel lotus that opens and folds in a smooth cosine rhythm.
- **5-4-3-2-1 Hunt** — A tactile sensory grounding game. Tap glowing bubbles as you notice 5 things you see, 4 you touch, 3 you hear, 2 you smell, and 1 you taste.

## Gentle by design

- **SOS Calm Kit.** Tap **SOS Calm** on the home screen for immediate reassurance, one-tap launches into Cloud Sigh, 5-4-3-2-1 Hunt, or Box Breathing, and 988 / 741741 crisis support information.
- **No streaks or fail states.** Every completed session adds **Calm Drops**, grows blooms in the **Calm Garden**, and unlocks hats for BreatheBuddy (*Sprout*, *Daisy Hat*, *Star Crown*, and *Sun Halo*). Nothing resets if you take a break.
- **Offline and private.** All progress and preferences live locally in `UserDefaults`. No accounts, analytics, or network calls.
- **Procedural audio and haptics.** [SoundManager](BreathePop/Audio/SoundManager.swift) synthesizes soft harmonic breath pads and transition chimes with `AVAudioEngine`—no bundled audio files required—paired with subtle `UIImpactFeedbackGenerator` cues and quick mute toggles.

## Run in Xcode

Open `BreathePop.xcodeproj`, select the **BreathePop** scheme, and choose an iPhone or iPad running iOS or iPadOS 18 or later. The project uses native Apple frameworks (`SwiftUI`, `AVFoundation`, `UIKit`) and adapts to both compact screens and wider unfolded layouts (such as iPhone Duo). Choose your development team under **Signing & Capabilities** for a physical device, then press **⌘R**.

```sh
xcodebuild -project BreathePop.xcodeproj -scheme BreathePop \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

If your shell points to Command Line Tools, prefix the command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Project structure

- [BreathTechnique.swift](BreathePop/Models/BreathTechnique.swift) — Technique definitions, phase timings, pace presets, and Buddy accessories.
- [ProgressStore.swift](BreathePop/Models/ProgressStore.swift) — Local `UserDefaults` persistence for Calm Drops, grown blooms, equipped accessories, and audio/haptics settings.
- [SoundManager.swift](BreathePop/Audio/SoundManager.swift) — Real-time `AVAudioSourceNode` breath pad, chime pings, celebration arpeggio, and haptic cues.
- [AmbientBackdrop.swift](BreathePop/Components/AmbientBackdrop.swift) & [PlayfulTheme.swift](BreathePop/Theme/PlayfulTheme.swift) — Animated pastel `MeshGradient`, floating bokeh bubbles, rounded typography, and card styling.
- [BreatheBuddyView.swift](BreathePop/Components/BreatheBuddyView.swift) — Animated companion with phase expressions, blinking, rosy cheeks, and unlockable accessories.
- [TechniqueVisualizers.swift](BreathePop/Components/TechniqueVisualizers.swift) — Bespoke visualizers for Box Breathing, Cloud Sigh, 4-7-8 Lantern, and Bloom Wave.
- [HomeView.swift](BreathePop/Views/HomeView.swift), [BreathSessionView.swift](BreathePop/Views/BreathSessionView.swift), [GroundingGameView.swift](BreathePop/Views/GroundingGameView.swift), [SOSCalmSheet.swift](BreathePop/Views/SOSCalmSheet.swift), [GardenView.swift](BreathePop/Views/GardenView.swift) — Core app screens and interactive flows.

## License

The [MIT License](LICENSE) permits free use, modification, and distribution, including in commercial products. Keep Christopher Garcia’s copyright notice and the MIT permission notice in all copies or substantial portions of the software.
