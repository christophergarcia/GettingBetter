import SwiftUI

struct SOSCalmSheet: View {
    var store: ProgressStore
    var onLaunchTechnique: (TechniqueKind) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: Color(hex: 0xFFC078),
                secondary: Color(hex: 0xFFA8A8),
                accent: Color(hex: 0xD0BFFF),
                intensity: 0.65
            )

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        Text("SOS Calm Kit")
                            .playfulFont(24, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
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

                    VStack(spacing: 10) {
                        BreatheBuddyView(
                            phase: .holdFull,
                            fullness: 0.72,
                            primaryColor: PlayfulTheme.coralSOS,
                            secondaryColor: Color(hex: 0xFFC078),
                            accessory: store.selectedAccessory,
                            size: 108
                        )

                        Text("You are safe right now.")
                            .playfulFont(22, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        Text("Anxiety spikes always crest and fall. Pick the gentlest doorway back to calm:")
                            .playfulFont(14, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .tactileCard(radius: 26)

                    // Big immediate options
                    sosActionCard(
                        title: "Ride the Craving: Urge Surf",
                        subtitle: "Watch the urge crest and fall like a gentle ocean wave",
                        icon: "water.waves",
                        topColor: Color(hex: 0x339AF0),
                        bottomColor: Color(hex: 0x1864AB)
                    ) {
                        onLaunchTechnique(.urgeSurf)
                    }

                    sosActionCard(
                        title: "Fastest Relief: Cloud Sigh",
                        subtitle: "Double sip inhale + long exhale (under 60 seconds)",
                        icon: "cloud.fill",
                        topColor: PlayfulTheme.coralSOS,
                        bottomColor: PlayfulTheme.coralSOSDeep
                    ) {
                        onLaunchTechnique(.physiologicalSigh)
                    }

                    sosActionCard(
                        title: "Ground My Mind: 5-4-3-2-1",
                        subtitle: "Pop colorful sensory gems to step out of racing thoughts",
                        icon: "hand.tap.fill",
                        topColor: Color(hex: 0xFFA94D),
                        bottomColor: Color(hex: 0xD9480F)
                    ) {
                        onLaunchTechnique(.grounding)
                    }

                    sosActionCard(
                        title: "Steady Anchor: Box Breathing",
                        subtitle: "Even 4-sided rainbow rhythm to regain control",
                        icon: "square.dashed",
                        topColor: Color(hex: 0x22B8CF),
                        bottomColor: Color(hex: 0x0C8599)
                    ) {
                        onLaunchTechnique(.box)
                    }

                    // Gentle crisis support resources
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "phone.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(Color(hex: 0x099268))
                            Text("If you need a real human right now")
                                .playfulFont(15, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                        }

                        Text("US & Canada: Call or text **988** (Suicide & Crisis Lifeline, free, 24/7). Text **HOME** to **741741** (Crisis Text Line). Substance & mental health support: **1-800-662-4357** (SAMHSA, free, confidential, 24/7).")
                            .playfulFont(13, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .tactileCard(tint: Color(hex: 0xE6FCF5).opacity(0.95), radius: 22)
                }
                .padding(20)
            }
        }
    }

    private func sosActionCard(
        title: String,
        subtitle: String,
        icon: String,
        topColor: Color,
        bottomColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SoundManager.shared.playPop(step: 1, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(.white.opacity(0.22)))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .playfulFont(16, .heavy)
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .playfulFont(12, .medium)
                        .foregroundStyle(.white.opacity(0.92))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.white.opacity(0.92))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ChunkyButtonStyle(
            topColor: topColor,
            bottomColor: bottomColor,
            cornerRadius: 22,
            verticalPadding: 14,
            horizontalPadding: 16,
            lipHeight: 5
        ))
    }
}
