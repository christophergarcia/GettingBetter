import SwiftUI

struct CalmHubView: View {
    var store: ProgressStore
    @Binding var selectedPace: PaceOption
    @Binding var selectedLength: SessionLength
    var onStartTechnique: (TechniqueKind) -> Void
    var onOpenSOS: () -> Void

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
                    VStack(spacing: 15) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Calm Studio")
                                    .playfulFont(26, .heavy)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Text("Breath games, grounding & urge surfing")
                                    .playfulFont(12.5, .semibold)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                            }
                            Spacer()
                            Button {
                                onOpenSOS()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "heart.fill")
                                        .font(.system(size: 12, weight: .bold))
                                    Text("SOS")
                                        .playfulFont(13, .heavy)
                                }
                            }
                            .buttonStyle(ChunkyButtonStyle(
                                topColor: PlayfulTheme.coralSOS,
                                bottomColor: PlayfulTheme.coralSOSDeep,
                                cornerRadius: 15,
                                verticalPadding: 9,
                                horizontalPadding: 13,
                                lipHeight: 3
                            ))
                        }

                        sessionControlsBar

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
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 26)
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                }
            }
        }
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
                                .background(Capsule().fill(selected ? Color(hex: 0x9775FA) : Color(hex: 0xF3F0FF)))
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
                                .background(Capsule().fill(selected ? Color(hex: 0x2EC4B6) : Color(hex: 0xE6FCF5)))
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
}

struct TechniqueCard: View {
    let technique: TechniqueKind
    let pace: PaceOption
    let sessionsDone: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [technique.primaryColor, technique.secondaryColor],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 50, height: 50)
                            .shadow(color: technique.primaryColor.opacity(0.32), radius: 8, y: 4)

                        Image(systemName: technique.iconName)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(technique.title)
                            .playfulFont(17, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        HStack(spacing: 6) {
                            Text(technique.tagline)
                                .playfulFont(11.5, .heavy)
                                .foregroundStyle(technique.deepTint)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(.white.opacity(0.88)))

                            Text(technique.paceLabel(for: pace))
                                .playfulFont(11.5, .bold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                        }
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 28))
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
            .padding(15)
            .tactileCard(
                tint: technique.cardTint,
                border: .white.opacity(0.92),
                shadow: technique.primaryColor.opacity(0.14),
                radius: 25
            )
        }
        .buttonStyle(SquishCardButtonStyle())
    }
}
