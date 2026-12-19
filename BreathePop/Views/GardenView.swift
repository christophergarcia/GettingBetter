import SwiftUI

struct GardenView: View {
    var store: ProgressStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: Color(hex: 0xB2F2BB),
                secondary: Color(hex: 0xFFE066),
                accent: Color(hex: 0xD0BFFF),
                intensity: 0.65
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Calm Garden")
                                .playfulFont(25, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            Text("Level \(store.gardenLevel) · \(store.levelTitle)")
                                .playfulFont(13, .bold)
                                .foregroundStyle(Color(hex: 0x099268))
                        }
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(PlayfulTheme.ink)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(.white.opacity(0.92)))
                        }
                    }

                    // Buddy showcase + stats
                    VStack(spacing: 14) {
                        BreatheBuddyView(
                            phase: .holdFull,
                            fullness: 0.78,
                            primaryColor: Color(hex: 0x38D9A9),
                            secondaryColor: Color(hex: 0xFFD43B),
                            accessory: store.selectedAccessory,
                            size: 120
                        )

                        HStack(spacing: 12) {
                            miniStat("\(store.calmDrops)", "Calm Drops", Color(hex: 0x22B8CF), "drop.fill")
                            miniStat("\(store.totalCycles)", "Cycles", Color(hex: 0x9775FA), "arrow.triangle.2.circlepath")
                            miniStat("\(store.totalMinutes)m", "Calm Time", Color(hex: 0xFF6B8A), "clock.fill")
                        }

                        // Level progress bar
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Next meadow level")
                                    .playfulFont(12, .bold)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                                Spacer()
                                Text("\(store.dropsIntoCurrentLevel)/6 drops")
                                    .playfulFont(12, .heavy)
                                    .foregroundStyle(Color(hex: 0x099268))
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color(hex: 0xE6FCF5)).frame(height: 10)
                                    Capsule()
                                        .fill(LinearGradient(colors: [Color(hex: 0x38D9A9), Color(hex: 0xFFD43B)], startPoint: .leading, endPoint: .trailing))
                                        .frame(width: max(12, geo.size.width * CGFloat(store.dropsIntoCurrentLevel) / 6.0), height: 10)
                                }
                            }
                            .frame(height: 10)
                        }
                    }
                    .padding(18)
                    .tactileCard(radius: 28)

                    // Buddy hats / accessories wardrobe
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Buddy Wardrobe")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(BuddyAccessory.allCases) { item in
                                    let unlocked = store.isUnlocked(item)
                                    let equipped = store.selectedAccessory == item
                                    Button {
                                        guard unlocked else { return }
                                        store.selectedAccessory = item
                                        SoundManager.shared.playPop(step: 5, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                    } label: {
                                        VStack(spacing: 6) {
                                            ZStack {
                                                Circle()
                                                    .fill(equipped ? Color(hex: 0x38D9A9) : (unlocked ? Color(hex: 0xF3F0FF) : Color(hex: 0xF1F3F5)))
                                                    .frame(width: 52, height: 52)
                                                Image(systemName: unlocked ? item.icon : "lock.fill")
                                                    .font(.system(size: 21, weight: .bold))
                                                    .foregroundStyle(equipped ? .white : (unlocked ? Color(hex: 0x7950F2) : PlayfulTheme.mutedInk.opacity(0.6)))
                                            }
                                            Text(item.title)
                                                .playfulFont(12, .heavy)
                                                .foregroundStyle(PlayfulTheme.ink)
                                            Text(unlocked ? (equipped ? "Equipped" : "Tap") : "\(item.requiredDrops) drops")
                                                .playfulFont(10, .bold)
                                                .foregroundStyle(equipped ? Color(hex: 0x099268) : PlayfulTheme.mutedInk)
                                        }
                                        .frame(width: 92)
                                        .padding(.vertical, 12)
                                        .tactileCard(
                                            tint: equipped ? Color(hex: 0xE6FCF5) : .white.opacity(0.92),
                                            border: equipped ? Color(hex: 0x38D9A9) : .white,
                                            radius: 20
                                        )
                                    }
                                    .buttonStyle(SquishCardButtonStyle())
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    // Grown blooms shelf
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Blooms")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(TechniqueKind.allCases) { tech in
                                let count = store.count(for: tech)
                                VStack(spacing: 8) {
                                    ZStack {
                                        Circle()
                                            .fill(count > 0 ? tech.cardTint : Color(hex: 0xF1F3F5))
                                            .frame(width: 52, height: 52)
                                        Image(systemName: count > 0 ? tech.iconName : "leaf")
                                            .font(.system(size: 22, weight: .bold))
                                            .foregroundStyle(count > 0 ? tech.primaryColor : PlayfulTheme.mutedInk.opacity(0.45))
                                    }
                                    Text(tech.bloomRewardName)
                                        .playfulFont(13, .heavy)
                                        .foregroundStyle(PlayfulTheme.ink)
                                        .multilineTextAlignment(.center)
                                    Text(count > 0 ? "×\(count) grown" : "Try \(tech.title)")
                                        .playfulFont(11, .bold)
                                        .foregroundStyle(count > 0 ? tech.deepTint : PlayfulTheme.mutedInk)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(14)
                                .tactileCard(tint: .white.opacity(0.92), radius: 22)
                            }
                        }
                    }

                    // Comfort toggles
                    VStack(spacing: 12) {
                        Toggle(isOn: Binding(
                            get: { store.soundEnabled },
                            set: { store.soundEnabled = $0 }
                        )) {
                            Label("Gentle breath chimes & pad", systemImage: "music.note")
                                .playfulFont(14, .bold)
                                .foregroundStyle(PlayfulTheme.ink)
                        }
                        .tint(Color(hex: 0x22B8CF))

                        Toggle(isOn: Binding(
                            get: { store.hapticsEnabled },
                            set: { store.hapticsEnabled = $0 }
                        )) {
                            Label("Soft haptic rhythm cues", systemImage: "waveform.path")
                                .playfulFont(14, .bold)
                                .foregroundStyle(PlayfulTheme.ink)
                        }
                        .tint(Color(hex: 0x9775FA))
                    }
                    .padding(16)
                    .tactileCard(radius: 22)
                }
                .padding(20)
            }
        }
    }

    private func miniStat(_ value: String, _ label: String, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
            Text(value)
                .playfulFont(18, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
            Text(label)
                .playfulFont(11, .bold)
                .foregroundStyle(PlayfulTheme.mutedInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color.opacity(0.10)))
    }
}
