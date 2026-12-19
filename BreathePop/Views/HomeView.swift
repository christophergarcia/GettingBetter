import SwiftUI

struct HomeView: View {
    var store: ProgressStore
    @Binding var selectedPace: PaceOption
    @Binding var selectedLength: SessionLength
    var onStartTechnique: (TechniqueKind) -> Void
    var onOpenSOS: () -> Void
    var onOpenGarden: () -> Void

    @State private var buddyWave = false

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > 540
            let columns = isWide
                ? [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
                : [GridItem(.flexible(), spacing: 14)]

            ZStack {
                AmbientBackdrop(
                    primary: Color(hex: 0xFFD8A8),
                    secondary: Color(hex: 0xB2F2BB),
                    accent: Color(hex: 0xA5D8FF),
                    intensity: 0.72
                )

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        topBar

                        heroCard(isWide: isWide)

                        sessionControlsBar

                        sectionHeader("Choose a Breath Game")

                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(TechniqueKind.allCases) { technique in
                                TechniqueCard(
                                    technique: technique,
                                    pace: selectedPace,
                                    sessionsDone: store.count(for: technique)
                                ) {
                                    SoundManager.shared.playPop(
                                        step: 2,
                                        soundEnabled: store.soundEnabled,
                                        hapticsEnabled: store.hapticsEnabled
                                    )
                                    onStartTechnique(technique)
                                }
                            }
                        }

                        quickGentleNote
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("BreathePop")
                    .playfulFont(26, .heavy)
                    .foregroundStyle(PlayfulTheme.ink)
                Text("Playful calm, anytime")
                    .playfulFont(13, .semibold)
                    .foregroundStyle(PlayfulTheme.mutedInk)
            }

            Spacer(minLength: 8)

            // Sound quick toggle
            Button {
                store.soundEnabled.toggle()
                if store.soundEnabled {
                    SoundManager.shared.playPop(step: 3, soundEnabled: true, hapticsEnabled: store.hapticsEnabled)
                }
            } label: {
                Image(systemName: store.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(store.soundEnabled ? PlayfulTheme.ink : PlayfulTheme.mutedInk)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(.white.opacity(0.9))
                            .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
                    )
            }
            .buttonStyle(SquishCardButtonStyle())
            .accessibilityLabel(store.soundEnabled ? "Mute sound" : "Enable sound")

            // Garden & Buddy Wardrobe pill
            Button {
                SoundManager.shared.playPop(step: 4, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                onOpenGarden()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: 0x22B8CF))
                    Text("\(store.calmDrops)")
                        .playfulFont(15, .heavy)
                        .foregroundStyle(PlayfulTheme.ink)
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(
                    Capsule()
                        .fill(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
                )
            }
            .buttonStyle(SquishCardButtonStyle())
            .accessibilityLabel("Open calm garden with \(store.calmDrops) drops")
        }
    }

    private func heroCard(isWide: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: isWide ? 20 : 12) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: 0xE09100))
                        Text("FEELING OVERWHELMED?")
                            .playfulFont(10.5, .heavy)
                            .foregroundStyle(Color(hex: 0xD9480F))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color(hex: 0xFFF3BF)))

                    Text("Take one tiny,\ncozy reset.")
                        .playfulFont(isWide ? 26 : 21, .heavy)
                        .foregroundStyle(PlayfulTheme.ink)
                        .fixedSize(horizontal: true, vertical: true)
                }

                Spacer(minLength: 4)

                Button {
                    buddyWave.toggle()
                    SoundManager.shared.playPop(step: 5, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                    onOpenGarden()
                } label: {
                    BreatheBuddyView(
                        phase: buddyWave ? .topUpInhale : .holdFull,
                        fullness: buddyWave ? 0.92 : 0.65,
                        primaryColor: Color(hex: 0x4CC9F0),
                        secondaryColor: Color(hex: 0x96F2D7),
                        accessory: store.selectedAccessory,
                        size: isWide ? 114 : 98
                    )
                }
                .buttonStyle(SquishCardButtonStyle())
                .accessibilityLabel("BreatheBuddy mascot, tap to visit garden")
            }

            HStack(spacing: 12) {
                Button {
                    SoundManager.shared.playPop(step: 0, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                    onStartTechnique(.box)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "square.dashed")
                            .font(.system(size: 15, weight: .bold))
                        Text("Box Reset")
                            .playfulFont(15, .heavy)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle(
                    topColor: Color(hex: 0x22B8CF),
                    bottomColor: Color(hex: 0x0C8599),
                    cornerRadius: 17,
                    verticalPadding: 12,
                    horizontalPadding: 14,
                    lipHeight: 4
                ))

                Button {
                    SoundManager.shared.playPop(step: 1, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                    onOpenSOS()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text("SOS Calm")
                            .playfulFont(15, .heavy)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle(
                    topColor: PlayfulTheme.coralSOS,
                    bottomColor: PlayfulTheme.coralSOSDeep,
                    cornerRadius: 17,
                    verticalPadding: 12,
                    horizontalPadding: 16,
                    lipHeight: 4
                ))
            }
        }
        .padding(18)
        .tactileCard(
            tint: Color.white.opacity(0.92),
            border: .white,
            shadow: Color(hex: 0x22B8CF).opacity(0.14),
            radius: 28
        )
    }

    private var sessionControlsBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Duration")
                    .playfulFont(13, .bold)
                    .foregroundStyle(PlayfulTheme.mutedInk)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(SessionLength.allCases) { len in
                        let selected = selectedLength == len
                        Button {
                            selectedLength = len
                            SoundManager.shared.playPop(step: 1, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                        } label: {
                            Text(len.label)
                                .playfulFont(13, .heavy)
                                .foregroundStyle(selected ? .white : PlayfulTheme.ink)
                                .frame(minWidth: 38)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(selected ? Color(hex: 0x9775FA) : Color(hex: 0xF3F0FF))
                                )
                        }
                        .buttonStyle(SquishCardButtonStyle())
                    }
                }
            }

            HStack {
                Text("Pace")
                    .playfulFont(13, .bold)
                    .foregroundStyle(PlayfulTheme.mutedInk)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(PaceOption.allCases) { pace in
                        let selected = selectedPace == pace
                        Button {
                            selectedPace = pace
                            SoundManager.shared.playPop(step: 3, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                        } label: {
                            Text(pace.rawValue)
                                .playfulFont(13, .heavy)
                                .foregroundStyle(selected ? .white : PlayfulTheme.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(selected ? Color(hex: 0x2EC4B6) : Color(hex: 0xE6FCF5))
                                )
                        }
                        .buttonStyle(SquishCardButtonStyle())
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .tactileCard(radius: 22)
    }

    private func sectionHeader(_ text: String) -> some View {
        HStack {
            Text(text)
                .playfulFont(18, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
            Spacer()
            Button {
                onOpenGarden()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Garden")
                        .playfulFont(13, .heavy)
                }
                .foregroundStyle(Color(hex: 0x099268))
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }

    private var quickGentleNote: some View {
        HStack(spacing: 12) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 20))
                .foregroundStyle(Color(hex: 0xFAB005))
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color(hex: 0xFFF3BF)))

            VStack(alignment: .leading, spacing: 2) {
                Text("No streaks. No pressure.")
                    .playfulFont(14, .heavy)
                    .foregroundStyle(PlayfulTheme.ink)
                Text("Even one slow exhale tells your nervous system you are safe.")
                    .playfulFont(12, .medium)
                    .foregroundStyle(PlayfulTheme.mutedInk)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .tactileCard(tint: Color.white.opacity(0.84), radius: 20)
    }
}

struct TechniqueCard: View {
    let technique: TechniqueKind
    let pace: PaceOption
    let sessionsDone: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    // Colorful icon medallion
                    ZStack {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [technique.primaryColor, technique.secondaryColor],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 54, height: 54)
                            .shadow(color: technique.primaryColor.opacity(0.32), radius: 8, y: 4)

                        Image(systemName: technique.iconName)
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(technique.title)
                                .playfulFont(18, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                            Spacer(minLength: 0)
                        }

                        HStack(spacing: 6) {
                            Text(technique.tagline)
                                .playfulFont(12, .heavy)
                                .foregroundStyle(technique.deepTint)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(.white.opacity(0.88)))

                            Text(technique.paceLabel(for: pace))
                                .playfulFont(12, .bold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                        }
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(technique.primaryColor)
                }

                Text(technique.description)
                    .playfulFont(13, .medium)
                    .foregroundStyle(PlayfulTheme.ink.opacity(0.78))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    ForEach(technique.bestForChips, id: \.self) { chip in
                        Text(chip)
                            .playfulFont(11, .bold)
                            .foregroundStyle(technique.deepTint.opacity(0.9))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(.white.opacity(0.72)))
                    }
                    Spacer()
                    if sessionsDone > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: 0xFAB005))
                            Text("\(sessionsDone)")
                                .playfulFont(11, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.white.opacity(0.85)))
                    }
                }
            }
            .padding(16)
            .tactileCard(
                tint: technique.cardTint,
                border: .white.opacity(0.92),
                shadow: technique.primaryColor.opacity(0.14),
                radius: 26
            )
        }
        .buttonStyle(SquishCardButtonStyle())
    }
}
