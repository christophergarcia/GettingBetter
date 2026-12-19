<h1 align="center">
  <img src="Screenshots/icon-256.png" width="80" alt=""><br>
  Getting Better
</h1>

<p align="center">Track days in recovery from anything, surf urges, check in with HALT, and grow a calm living garden with playful, evidence-based breathwork and grounding tools on iPhone and iPad. Your data is never collected, never shared, and never leaves your device.</p>

<p align="center">
  <a href="https://cmgarcia.com/gettingbetter/">Product page</a> ·
  <a href="https://cmgarcia.com/gettingbetter/#tour">App tour</a> ·
  <a href="https://cmgarcia.com/">Christopher Garcia</a>
</p>

<p align="center">
  <img src="Screenshots/home.png" width="29%" alt="Home screen showing recovery day counter, Urge Surf, Box Reset, SOS buttons, living Recovery Garden preview, and daily HALT check-in">
  &nbsp;
  <img src="Screenshots/track.png" width="29%" alt="Recovery tracker showing multi-goal day counter, preserved total days, compassionate slip reset, and garden milestones">
  &nbsp;
  <img src="Screenshots/garden.png" width="29%" alt="Living Recovery Garden with animated meadow, watering button, dew drops, and unlockable Buddy Wardrobe">
</p>

<p align="center">
  <img src="Screenshots/calm.png" width="29%" alt="Calm Studio with Box Breathing, Cloud Sigh, 4-7-8 Lantern, Bloom Wave, 5-4-3-2-1 Hunt, and Urge Surf">
  &nbsp;
  <img src="Screenshots/urge.png" width="29%" alt="Urge Surf MBRP wave practice rating craving intensity before surfing">
  &nbsp;
  <img src="Screenshots/plan.png" width="29%" alt="Coping Plan with 988 and SAMHSA crisis info, My Reasons Why, and If-Then plans">
</p>

## Evidence-based recovery, kept gentle

Getting Better blends playful SwiftUI gamification with practical, research-backed recovery tools—formerly released as *BreathePop*:

- **Multi-goal recovery tracker.** Track days and hours from substances, alcohol, nicotine/vaping, self-harm, gambling, screens, disordered eating, unhelpful habits, or any personal goal.
- **Compassionate slip resets (Marlatt & Gordon).** If a slip happens, nothing you built is erased. Your prior days bank into your preserved **Total Days**, your **Longest Run** stays recorded, and every flower in your garden stays alive. Log an optional trigger reflection and a kind note to yourself.
- **Urge Surfing (MBRP).** Ride an animated pastel wave (`2m / 3m / 5m`) while observing where the urge sits in your body. Rate intensity before and after to see real proof that cravings peak and soften.
- **Daily HALT & Mood Check-In.** Check mood, urge level (0–10), **Hungry / Angry / Lonely / Tired / Stressed / Bored** triggers with quick suggestions, and a tiny daily win or gratitude note.
- **Coping & Safety Plan.** Inspired by Stanley-Brown safety planning, DBT TIPP skills, and Gollwitzer's implementation intentions—editable **My Reasons Why**, **If–Then Plans**, **Safe People** (one-tap call/text), **Early Warning Signs**, and always-visible **988 / 741741 / SAMHSA 1-800-662-4357** crisis support.

## Calm Studio (breathwork & grounding)

- **Box Breathing (`4·4·4·4`)** — Glowing rainbow square track with a gliding star-orb and adjustable `3s / 4s / 5s` pace.
- **Cloud Sigh (`2+1·6`)** — Physiological sigh (double inhale + long bubble-blowing exhale) for fast stress relief.
- **4-7-8 Lantern (`4·7·8`)** — Expanding sunlit rings and fireflies during the hold, with a gentle `4·4·6` option.
- **Bloom Wave (`5.5·5.5`)** — Hold-free coherent breathing guided by an eight-petal pastel lotus.
- **5-4-3-2-1 Hunt** — Interactive tactile bubble-popping sensory grounding game.
- **Urge Surf (`MBRP`)** — Animated ocean wave timer with before/after urge intensity tracking.

## Growing your Recovery Garden

Every recovery day, milestone (`24 Hours` to `1 Year`), completed breath session, surfed urge, and daily HALT check-in plants new swaying flowers, sprouts, blossom trees, and lanterns in an animated sunlit meadow. Earn **Calm Drops**, tap **Water Garden** for animated rain drops, and unlock accessories for Buddy (*Sprout*, *Daisy Hat*, *Sun Hat*, *Star Crown*, *Sun Halo*). Nothing dies or wilts if you take a break.

## Offline and private

**Your data is never collected, never shared, and never leaves your device.** All goals, reflections, check-ins, contacts, and garden progress stay strictly on your iPhone or iPad in `UserDefaults`. There are no accounts, no servers, no analytics, no tracking, no ads, and no subscriptions. [SoundManager](GettingBetter/Audio/SoundManager.swift) synthesizes soft breath pads and chimes locally with `AVAudioEngine`.

## Run in Xcode

Open `GettingBetter.xcodeproj`, select the **GettingBetter** scheme, and choose an iPhone or iPad running iOS or iPadOS 18 or later. The app adapts to compact phones, foldable iPhone Duo displays (including the vertical side tab rail), and iPad widths. Choose your development team under **Signing & Capabilities** for a physical device, then press **⌘R**.

```sh
xcodebuild -project GettingBetter.xcodeproj -scheme GettingBetter \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

If your shell points to Command Line Tools, prefix the command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Project structure

- [RecoveryModels.swift](GettingBetter/Models/RecoveryModels.swift) — Recovery categories, goals, milestones, slip reflections, HALT check-ins, urge logs, If–Then plans, safe contacts, and coping tips.
- [BreathTechnique.swift](GettingBetter/Models/BreathTechnique.swift) — Breathwork phase timings, pace presets, and Buddy accessories.
- [ProgressStore.swift](GettingBetter/Models/ProgressStore.swift) — Local `UserDefaults` persistence for recovery goals, garden metrics, and preferences.
- [RecoveryGardenCanvas.swift](GettingBetter/Components/RecoveryGardenCanvas.swift) — Animated sunlit meadow with swaying blooms, butterflies, rainbow arch, and watering rain.
- [SoundManager.swift](GettingBetter/Audio/SoundManager.swift) — Procedural `AVAudioSourceNode` breath chords, chimes, celebration arpeggio, and haptics.
- [HomeView.swift](GettingBetter/Views/HomeView.swift), [RecoveryView.swift](GettingBetter/Views/RecoveryView.swift), [CheckInSheet.swift](GettingBetter/Views/CheckInSheet.swift), [CalmHubView.swift](GettingBetter/Views/CalmHubView.swift), [PlanView.swift](GettingBetter/Views/PlanView.swift), [UrgeSurfView.swift](GettingBetter/Views/UrgeSurfView.swift), [GardenView.swift](GettingBetter/Views/GardenView.swift), [SOSCalmSheet.swift](GettingBetter/Views/SOSCalmSheet.swift).

## License

The [MIT License](LICENSE) permits free use, modification, and distribution, including in commercial products. Keep Christopher Garcia’s copyright notice and the MIT permission notice in all copies or substantial portions of the software.
