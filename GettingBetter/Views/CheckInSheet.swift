import SwiftUI

struct CheckInSheet: View {
    var store: ProgressStore
    @Environment(\.dismiss) private var dismiss

    @State private var mood: MoodRating = .okay
    @State private var urgeLevel: Int = 3
    @State private var selectedFlags: Set<HALTFlag> = []
    @State private var note = ""
    @State private var saved = false

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: mood.color,
                secondary: Color(hex: 0xB2F2BB),
                accent: Color(hex: 0xD0EBFF),
                intensity: 0.65
            )

            if saved {
                VStack(spacing: 16) {
                    Spacer()
                    ZStack {
                        ConfettiBurstView(color: Color(hex: 0x38D9A9), count: 20)
                        BreatheBuddyView(
                            phase: .holdFull,
                            fullness: 0.9,
                            primaryColor: Color(hex: 0x38D9A9),
                            secondaryColor: Color(hex: 0xFFE066),
                            accessory: store.selectedAccessory,
                            size: 132
                        )
                    }
                    .frame(height: 170)

                    Text("Check-in planted!")
                        .playfulFont(28, .heavy)
                        .foregroundStyle(PlayfulTheme.ink)
                    Text("You watered your garden and earned +4 Calm Drops.")
                        .playfulFont(15, .medium)
                        .foregroundStyle(PlayfulTheme.mutedInk)
                        .multilineTextAlignment(.center)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Text("Back Home")
                            .playfulFont(17, .heavy)
                            .frame(minWidth: 180)
                    }
                    .buttonStyle(ChunkyButtonStyle(
                        topColor: Color(hex: 0x38D9A9),
                        bottomColor: Color(hex: 0x099268),
                        cornerRadius: 22,
                        verticalPadding: 14
                    ))
                    .padding(.bottom, 22)
                }
                .padding(24)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily Check-In")
                                    .playfulFont(24, .heavy)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Text("HALT awareness · +4 Calm Drops")
                                    .playfulFont(12, .bold)
                                    .foregroundStyle(Color(hex: 0x099268))
                            }
                            Spacer()
                            Button { dismiss() } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(PlayfulTheme.ink)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(.white.opacity(0.92)))
                            }
                        }

                        // Mood picker
                        VStack(alignment: .leading, spacing: 12) {
                            Text("How are you holding up today?")
                                .playfulFont(15, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)

                            HStack(spacing: 8) {
                                ForEach(MoodRating.allCases) { item in
                                    let active = mood == item
                                    Button {
                                        mood = item
                                        SoundManager.shared.playPop(step: item.rawValue, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                    } label: {
                                        VStack(spacing: 5) {
                                            Image(systemName: item.icon)
                                                .font(.system(size: 21, weight: .bold))
                                                .foregroundStyle(active ? .white : item.color)
                                                .frame(width: 46, height: 46)
                                                .background(Circle().fill(active ? item.color : item.color.opacity(0.16)))
                                            Text(item.label)
                                                .playfulFont(11, .bold)
                                                .foregroundStyle(active ? PlayfulTheme.ink : PlayfulTheme.mutedInk)
                                        }
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(SquishCardButtonStyle())
                                }
                            }
                        }
                        .padding(16)
                        .tactileCard(radius: 24)

                        // Urge slider
                        VStack(spacing: 8) {
                            HStack {
                                Text("Urge / craving level")
                                    .playfulFont(15, .heavy)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Spacer()
                                Text("\(urgeLevel)/10")
                                    .playfulFont(18, .heavy)
                                    .foregroundStyle(urgeLevel >= 7 ? PlayfulTheme.coralSOS : Color(hex: 0x22B8CF))
                            }
                            Slider(value: Binding(
                                get: { Double(urgeLevel) },
                                set: { urgeLevel = Int($0.rounded()) }
                            ), in: 0...10, step: 1)
                            .tint(urgeLevel >= 7 ? PlayfulTheme.coralSOS : Color(hex: 0x22B8CF))
                        }
                        .padding(16)
                        .tactileCard(radius: 22)

                        // HALT flags
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Quick HALT check (tap any that apply)")
                                .playfulFont(15, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                ForEach(HALTFlag.allCases) { flag in
                                    let active = selectedFlags.contains(flag)
                                    Button {
                                        if active { selectedFlags.remove(flag) } else { selectedFlags.insert(flag) }
                                        SoundManager.shared.playPop(step: 2, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                    } label: {
                                        VStack(spacing: 5) {
                                            Image(systemName: flag.icon)
                                                .font(.system(size: 16, weight: .bold))
                                            Text(flag.rawValue)
                                                .playfulFont(12, .heavy)
                                        }
                                        .foregroundStyle(active ? .white : PlayfulTheme.ink)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                        .background(
                                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                .fill(active ? Color(hex: 0x9775FA) : Color(hex: 0xF3F0FF))
                                        )
                                    }
                                    .buttonStyle(SquishCardButtonStyle())
                                }
                            }

                            if let first = HALTFlag.allCases.first(where: { selectedFlags.contains($0) }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "lightbulb.fill")
                                        .foregroundStyle(Color(hex: 0xFAB005))
                                    Text(first.suggestion)
                                        .playfulFont(12, .semibold)
                                        .foregroundStyle(PlayfulTheme.ink)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xFFF3BF)))
                            }
                        }
                        .padding(16)
                        .tactileCard(radius: 24)

                        // Tiny win / gratitude note
                        VStack(alignment: .leading, spacing: 8) {
                            Text("One tiny win or thing I'm grateful for")
                                .playfulFont(14, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            TextField("Optional—even 'got out of bed' counts", text: $note, axis: .vertical)
                                .playfulFont(14, .medium)
                                .lineLimit(2...4)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xF8F9FA)))
                        }
                        .padding(16)
                        .tactileCard(radius: 22)

                        Button {
                            store.recordCheckIn(
                                mood: mood,
                                urgeLevel: urgeLevel,
                                haltFlags: HALTFlag.allCases.filter { selectedFlags.contains($0) },
                                note: note
                            )
                            SoundManager.shared.playCelebration(soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                                saved = true
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "drop.fill")
                                Text("Save Check-In & Water Garden")
                                    .playfulFont(16, .heavy)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(ChunkyButtonStyle(
                            topColor: Color(hex: 0x38D9A9),
                            bottomColor: Color(hex: 0x099268),
                            cornerRadius: 20,
                            verticalPadding: 14
                        ))
                    }
                    .padding(20)
                }
            }
        }
    }
}
