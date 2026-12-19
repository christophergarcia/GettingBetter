import SwiftUI

struct GardenView: View {
    var store: ProgressStore
    var showsCloseButton: Bool = true
    @Environment(\.dismiss) private var dismiss
    @State private var watering = false

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: Color(hex: 0xB2F2BB),
                secondary: Color(hex: 0xFFE066),
                accent: Color(hex: 0xD0BFFF),
                intensity: 0.65
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Recovery Garden")
                                .playfulFont(26, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            Text("Level \(store.gardenLevel) · \(store.gardenGrowthStage)")
                                .playfulFont(13, .bold)
                                .foregroundStyle(Color(hex: 0x099268))
                        }
                        Spacer()
                        if showsCloseButton {
                            Button { dismiss() } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(PlayfulTheme.ink)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(.white.opacity(0.92)))
                            }
                        }
                    }

                    // Living animated meadow!
                    RecoveryGardenCanvas(
                        bloomCount: store.gardenBloomCount,
                        milestonesUnlocked: store.unlockedMilestonesCount,
                        accessory: store.selectedAccessory,
                        wateringBurst: watering,
                        height: 240,
                        showBuddy: true
                    )

                    // Playful Watering Can button
                    Button {
                        guard !watering else { return }
                        watering = true
                        store.waterGarden()
                        SoundManager.shared.playPop(step: 6, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                            watering = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "drop.fill")
                                .font(.system(size: 15, weight: .bold))
                            Text(watering ? "Watering your blooms…" : "Water Garden (+1 Calm Drop)")
                                .playfulFont(15, .heavy)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChunkyButtonStyle(
                        topColor: Color(hex: 0x22B8CF),
                        bottomColor: Color(hex: 0x0C8599),
                        cornerRadius: 20,
                        verticalPadding: 13
                    ))

                    // Stats & Level progress
                    VStack(spacing: 12) {
                        HStack(spacing: 10) {
                            miniStat("\(store.gardenBloomCount)", "Plants", Color(hex: 0x2B8A3E), "leaf.fill")
                            miniStat("\(store.calmDrops)", "Drops", Color(hex: 0x22B8CF), "drop.fill")
                            miniStat(store.totalDaysAcrossGoals >= 365 ? (store.primaryGoal?.smartDurationText(compact: true) ?? "\(store.totalDaysAcrossGoals.formatted())d") : "\(store.totalDaysAcrossGoals.formatted())d", "Recovery", Color(hex: 0x9775FA), "calendar")
                            miniStat("\(store.sessionCount)", "Practices", Color(hex: 0xFF6B8A), "sparkles")
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Next level (\(store.levelTitle))")
                                    .playfulFont(12, .bold)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                                Spacer()
                                Text("\(store.dropsIntoCurrentLevel)/8 drops")
                                    .playfulFont(12, .heavy)
                                    .foregroundStyle(Color(hex: 0x099268))
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color(hex: 0xE6FCF5)).frame(height: 10)
                                    Capsule()
                                        .fill(LinearGradient(colors: [Color(hex: 0x38D9A9), Color(hex: 0xFFD43B)], startPoint: .leading, endPoint: .trailing))
                                        .frame(width: max(12, geo.size.width * CGFloat(store.dropsIntoCurrentLevel) / 8.0), height: 10)
                                }
                            }
                            .frame(height: 10)
                        }
                    }
                    .padding(16)
                    .tactileCard(radius: 24)

                    // Buddy Wardrobe
                    VStack(alignment: .leading, spacing: 10) {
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
                                                    .frame(width: 50, height: 50)
                                                Image(systemName: unlocked ? item.icon : "lock.fill")
                                                    .font(.system(size: 20, weight: .bold))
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

                    // Grown Blooms shelf
                    VStack(alignment: .leading, spacing: 10) {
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
                                            .frame(width: 50, height: 50)
                                        Image(systemName: count > 0 ? tech.iconName : "leaf")
                                            .font(.system(size: 21, weight: .bold))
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
                                .padding(13)
                                .tactileCard(tint: .white.opacity(0.92), radius: 22)
                            }
                        }
                    }

                    // Comfort toggles
                    VStack(spacing: 12) {
                        Toggle(isOn: Binding(get: { store.soundEnabled }, set: { store.soundEnabled = $0 })) {
                            Label("Gentle breath chimes & pad", systemImage: "music.note")
                                .playfulFont(14, .bold)
                                .foregroundStyle(PlayfulTheme.ink)
                        }
                        .tint(Color(hex: 0x22B8CF))

                        Toggle(isOn: Binding(get: { store.hapticsEnabled }, set: { store.hapticsEnabled = $0 })) {
                            Label("Soft haptic rhythm cues", systemImage: "waveform.path")
                                .playfulFont(14, .bold)
                                .foregroundStyle(PlayfulTheme.ink)
                        }
                        .tint(Color(hex: 0x9775FA))
                    }
                    .padding(16)
                    .tactileCard(radius: 22)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 26)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func miniStat(_ value: String, _ label: String, _ color: Color, _ icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color)
            Text(value)
                .playfulFont(16, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(label)
                .playfulFont(10, .bold)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(color.opacity(0.10)))
    }
}
