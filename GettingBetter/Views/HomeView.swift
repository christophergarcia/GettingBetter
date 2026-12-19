import SwiftUI

struct HomeView: View {
    var store: ProgressStore
    var onStartTechnique: (TechniqueKind) -> Void
    var onOpenSOS: () -> Void
    var onOpenCheckIn: () -> Void
    var onSwitchTab: (AppTab) -> Void

    @State private var buddyWave = false

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > 560

            ZStack {
                AmbientBackdrop(
                    primary: Color(hex: 0xB2F2BB),
                    secondary: Color(hex: 0xFFE8CC),
                    accent: Color(hex: 0xA5D8FF),
                    intensity: 0.72
                )

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 15) {
                        topBar

                        // Hero recovery day counter card
                        if let goal = store.primaryGoal {
                            primaryRecoveryCard(goal: goal, isWide: isWide)
                        }

                        // Quick crisis & calm actions row
                        HStack(spacing: 10) {
                            Button {
                                SoundManager.shared.playPop(step: 0, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                onStartTechnique(.urgeSurf)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "water.waves")
                                        .font(.system(size: 14, weight: .bold))
                                    Text("Urge Surf")
                                        .playfulFont(14, .heavy)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(ChunkyButtonStyle(
                                topColor: Color(hex: 0x339AF0),
                                bottomColor: Color(hex: 0x1864AB),
                                cornerRadius: 17,
                                verticalPadding: 12,
                                horizontalPadding: 10,
                                lipHeight: 4
                            ))

                            Button {
                                SoundManager.shared.playPop(step: 2, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                onStartTechnique(.box)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "square.dashed")
                                        .font(.system(size: 14, weight: .bold))
                                    Text("Box Reset")
                                        .playfulFont(14, .heavy)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(ChunkyButtonStyle(
                                topColor: Color(hex: 0x22B8CF),
                                bottomColor: Color(hex: 0x0C8599),
                                cornerRadius: 17,
                                verticalPadding: 12,
                                horizontalPadding: 10,
                                lipHeight: 4
                            ))

                            Button {
                                SoundManager.shared.playPop(step: 1, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                                onOpenSOS()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "heart.fill")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("SOS")
                                        .playfulFont(14, .heavy)
                                        .lineLimit(1)
                                }
                                .frame(minWidth: 74)
                            }
                            .buttonStyle(ChunkyButtonStyle(
                                topColor: PlayfulTheme.coralSOS,
                                bottomColor: PlayfulTheme.coralSOSDeep,
                                cornerRadius: 17,
                                verticalPadding: 12,
                                horizontalPadding: 12,
                                lipHeight: 4
                            ))
                        }

                        // Living Recovery Garden preview
                        Button {
                            SoundManager.shared.playPop(step: 4, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            onSwitchTab(.garden)
                        } label: {
                            VStack(spacing: 8) {
                                HStack {
                                    HStack(spacing: 6) {
                                        Image(systemName: "leaf.fill")
                                            .foregroundStyle(Color(hex: 0x2B8A3E))
                                        Text("Your Recovery Garden")
                                            .playfulFont(15, .heavy)
                                            .foregroundStyle(PlayfulTheme.ink)
                                    }
                                    Spacer()
                                    Text(store.gardenGrowthStage)
                                        .playfulFont(11.5, .heavy)
                                        .foregroundStyle(Color(hex: 0x099268))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Color(hex: 0xE6FCF5)))
                                }

                                RecoveryGardenCanvas(
                                    bloomCount: store.gardenBloomCount,
                                    milestonesUnlocked: store.unlockedMilestonesCount,
                                    accessory: store.selectedAccessory,
                                    wateringBurst: false,
                                    height: isWide ? 185 : 158,
                                    showBuddy: true
                                )
                            }
                            .padding(14)
                            .tactileCard(radius: 26)
                        }
                        .buttonStyle(SquishCardButtonStyle())

                        // Daily HALT Check-In card
                        Button {
                            SoundManager.shared.playPop(step: 3, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            onOpenCheckIn()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: store.hasCheckedInToday ? "checkmark.seal.fill" : "sun.max.fill")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(store.hasCheckedInToday ? Color(hex: 0x2EC4B6) : Color(hex: 0xFAB005))
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(store.hasCheckedInToday ? Color(hex: 0xE6FCF5) : Color(hex: 0xFFF3BF)))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.hasCheckedInToday ? "Checked in today — nice work!" : "Daily HALT Check-In")
                                        .playfulFont(15, .heavy)
                                        .foregroundStyle(PlayfulTheme.ink)
                                    Text(store.hasCheckedInToday ? "Tap to add another mood reflection anytime." : "Check mood, urges & water your garden (+4 drops).")
                                        .playfulFont(12, .medium)
                                        .foregroundStyle(PlayfulTheme.mutedInk)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                            }
                            .padding(14)
                            .tactileCard(radius: 22)
                        }
                        .buttonStyle(SquishCardButtonStyle())

                        // Evidence-based reminder
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(Color(hex: 0x7950F2))
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(Color(hex: 0xF3F0FF)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Progress never resets to zero.")
                                    .playfulFont(13.5, .heavy)
                                    .foregroundStyle(PlayfulTheme.ink)
                                Text("Every day, breath, and surfed urge stays planted in your garden.")
                                    .playfulFont(12, .medium)
                                    .foregroundStyle(PlayfulTheme.mutedInk)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(13)
                        .tactileCard(tint: Color.white.opacity(0.86), radius: 20)

                        // Privacy footer
                        HStack(spacing: 7) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: 0x099268))
                            Text("Private by design. Your data is never collected, never shared, and never leaves your device.")
                                .playfulFont(11.5, .semibold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 12)
                        .padding(.top, 2)
                        .padding(.bottom, 4)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 820)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Getting Better")
                    .playfulFont(26, .heavy)
                    .foregroundStyle(PlayfulTheme.ink)
                Text("Grow calm, one day at a time")
                    .playfulFont(12.5, .semibold)
                    .foregroundStyle(PlayfulTheme.mutedInk)
            }

            Spacer(minLength: 6)

            Button {
                store.soundEnabled.toggle()
                if store.soundEnabled {
                    SoundManager.shared.playPop(step: 3, soundEnabled: true, hapticsEnabled: store.hapticsEnabled)
                }
            } label: {
                Image(systemName: store.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(store.soundEnabled ? PlayfulTheme.ink : PlayfulTheme.mutedInk)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(.white.opacity(0.9)).shadow(color: .black.opacity(0.06), radius: 6, y: 3))
            }
            .buttonStyle(SquishCardButtonStyle())

            Button {
                SoundManager.shared.playPop(step: 4, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                onSwitchTab(.garden)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(hex: 0x22B8CF))
                    Text("\(store.calmDrops)")
                        .playfulFont(14, .heavy)
                        .foregroundStyle(PlayfulTheme.ink)
                }
                .padding(.horizontal, 11)
                .frame(height: 38)
                .background(Capsule().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.06), radius: 6, y: 3))
            }
            .buttonStyle(SquishCardButtonStyle())
        }
    }

    private func primaryRecoveryCard(goal: RecoveryGoal, isWide: Bool) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let ring = goal.ringDisplay(now: now)
            let totalDays = goal.currentDays(now: now)
            let next = goal.nextMilestone(now: now)
            let progress = goal.milestoneProgress(now: now)

            Button {
                onSwitchTab(.track)
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .stroke(goal.category.primaryColor.opacity(0.18), lineWidth: 9)
                            .frame(width: 88, height: 88)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(
                                LinearGradient(colors: [goal.category.primaryColor, Color(hex: 0x38D9A9)], startPoint: .top, endPoint: .bottom),
                                style: StrokeStyle(lineWidth: 9, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 88, height: 88)

                        VStack(spacing: 0) {
                            Text(ring.value)
                                .playfulFont(28, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text(ring.unit)
                                .playfulFont(9, .heavy)
                                .foregroundStyle(goal.category.deepTint)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(width: 62)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: goal.category.icon)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(goal.category.deepTint)
                            Text(goal.category.rawValue.uppercased())
                                .playfulFont(10, .heavy)
                                .foregroundStyle(goal.category.deepTint)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(goal.category.cardTint))

                        Text(goal.title)
                            .playfulFont(16.5, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Text(totalDays >= 30
                             ? "\(goal.smartDurationText(now: now, compact: true)) (\(totalDays.formatted())d) · Next: \(next.bloomName)"
                             : "\(goal.shortSummaryText(now: now)) · Next: \(next.bloomName)")
                            .playfulFont(12, .semibold)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(PlayfulTheme.mutedInk.opacity(0.65))
                }
                .padding(16)
                .tactileCard(
                    tint: .white.opacity(0.95),
                    border: .white,
                    shadow: goal.category.primaryColor.opacity(0.15),
                    radius: 26
                )
            }
            .buttonStyle(SquishCardButtonStyle())
        }
    }
}
