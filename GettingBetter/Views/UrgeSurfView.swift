import Combine
import Combine
import SwiftUI

struct UrgeSurfView: View {
    var store: ProgressStore
    var onClose: () -> Void

    private enum Stage {
        case checkBefore
        case surfing
        case checkAfter
        case complete
    }

    @State private var stage: Stage = .checkBefore
    @State private var intensityBefore = 7
    @State private var intensityAfter = 3
    @State private var selectedSensation = "Restless chest"
    @State private var durationMinutes = 3

    @State private var elapsed: TimeInterval = 0
    @State private var isPaused = false
    @State private var lastTick = Date()
    private let timer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    private let sensations = [
        "Restless chest", "Racing thoughts", "Tight jaw / shoulders",
        "Restless hands", "Pit in stomach", "Heavy fatigue"
    ]

    private var targetSeconds: TimeInterval {
        TimeInterval(durationMinutes * 60)
    }

    private var progress: Double {
        min(1.0, elapsed / max(1.0, targetSeconds))
    }

    private var coachingMessage: String {
        switch progress {
        case ..<0.20: return "Notice where the urge lives in your body—without fighting it."
        case ..<0.40: return "Urges swell like waves. Breathe slowly as you float on top."
        case ..<0.65: return "You're at the crest. Curiosity helps more than pushing away."
        case ..<0.85: return "Every wave peaks and softens. Notice even a tiny shift."
        default: return "Almost back to shore. You stayed steady through the swell."
        }
    }

    private var remainingText: String {
        let left = max(0, Int(ceil(targetSeconds - elapsed)))
        return String(format: "%d:%02d", left / 60, left % 60)
    }

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: Color(hex: 0x339AF0),
                secondary: Color(hex: 0x63E6BE),
                accent: Color(hex: 0xFFE066),
                intensity: 0.72
            )

            VStack(spacing: 14) {
                // Header
                HStack {
                    Button {
                        SoundManager.shared.silencePad()
                        onClose()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(PlayfulTheme.ink)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.06), radius: 6, y: 3))
                    }
                    .buttonStyle(SquishCardButtonStyle())

                    Spacer()

                    VStack(spacing: 1) {
                        Text("Urge Surf")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                        Text("MBRP Wave Practice")
                            .playfulFont(11, .bold)
                            .foregroundStyle(Color(hex: 0x1864AB))
                    }

                    Spacer()

                    Color.clear.frame(width: 42, height: 42)
                }

                switch stage {
                case .checkBefore:
                    beforeView
                case .surfing:
                    surfingView
                case .checkAfter:
                    afterView
                case .complete:
                    completeView
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .onReceive(timer) { now in
            guard stage == .surfing && !isPaused else {
                lastTick = now
                return
            }
            let dt = min(0.1, max(0, now.timeIntervalSince(lastTick)))
            lastTick = now
            elapsed += dt
            if elapsed >= targetSeconds {
                SoundManager.shared.playChime(note: 587.33, enabled: store.soundEnabled)
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    stage = .checkAfter
                }
            }
        }
    }

    private var beforeView: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                BreatheBuddyView(
                    phase: .holdFull,
                    fullness: 0.7,
                    primaryColor: Color(hex: 0x339AF0),
                    secondaryColor: Color(hex: 0x63E6BE),
                    accessory: store.selectedAccessory,
                    size: 100
                )

                Text("Ride the wave, don't fight it.")
                    .playfulFont(25, .heavy)
                    .foregroundStyle(PlayfulTheme.ink)
                    .multilineTextAlignment(.center)

                Text("Research shows urges rise, crest, and subside within minutes when observed calmly. Let's measure yours before we surf.")
                    .playfulFont(14, .medium)
                    .foregroundStyle(PlayfulTheme.mutedInk)
                    .multilineTextAlignment(.center)

                VStack(spacing: 10) {
                    HStack {
                        Text("How strong is the urge right now?")
                            .playfulFont(14, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                        Spacer()
                        Text("\(intensityBefore)/10")
                            .playfulFont(20, .heavy)
                            .foregroundStyle(Color(hex: 0x1864AB))
                    }
                    Slider(value: Binding(
                        get: { Double(intensityBefore) },
                        set: { intensityBefore = Int($0.rounded()) }
                    ), in: 1...10, step: 1)
                    .tint(Color(hex: 0x339AF0))
                }
                .padding(16)
                .tactileCard(radius: 22)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Where do you feel it?")
                        .playfulFont(14, .heavy)
                        .foregroundStyle(PlayfulTheme.ink)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(sensations, id: \.self) { sens in
                            let active = selectedSensation == sens
                            Button {
                                selectedSensation = sens
                                SoundManager.shared.playPop(step: 1, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                            } label: {
                                Text(sens)
                                    .playfulFont(12, .bold)
                                    .foregroundStyle(active ? .white : PlayfulTheme.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(Capsule().fill(active ? Color(hex: 0x339AF0) : Color(hex: 0xE7F5FF)))
                            }
                            .buttonStyle(SquishCardButtonStyle())
                        }
                    }
                }
                .padding(16)
                .tactileCard(radius: 22)

                HStack(spacing: 10) {
                    Text("Wave length")
                        .playfulFont(13, .bold)
                        .foregroundStyle(PlayfulTheme.mutedInk)
                    Spacer()
                    ForEach([2, 3, 5], id: \.self) { mins in
                        Button {
                            durationMinutes = mins
                        } label: {
                            Text("\(mins) min")
                                .playfulFont(13, .heavy)
                                .foregroundStyle(durationMinutes == mins ? .white : PlayfulTheme.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(durationMinutes == mins ? Color(hex: 0x2EC4B6) : Color(hex: 0xE6FCF5)))
                        }
                        .buttonStyle(SquishCardButtonStyle())
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .tactileCard(radius: 20)

                Button {
                    elapsed = 0
                    isPaused = false
                    lastTick = Date()
                    SoundManager.shared.playPop(step: 4, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        stage = .surfing
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "water.waves")
                            .font(.system(size: 16, weight: .bold))
                        Text("Start Surfing")
                            .playfulFont(17, .heavy)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle(
                    topColor: Color(hex: 0x339AF0),
                    bottomColor: Color(hex: 0x1864AB),
                    cornerRadius: 20,
                    verticalPadding: 14
                ))
            }
            .padding(.top, 14)
            .padding(.bottom, 16)
        }
    }

    private var surfingView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 4)

            Text(coachingMessage)
                .playfulFont(20, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .animation(.easeInOut(duration: 0.35), value: coachingMessage)

            // Animated pastel ocean wave canvas with BreatheBuddy surfing the crest!
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let waveCurveHeight = sin(progress * .pi) // swells gracefully to peak and softens!
                let bob = sin(t * 2.2) * 10
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let crestY = h * (0.64 - CGFloat(waveCurveHeight) * 0.24) + CGFloat(bob)

                    ZStack {
                        Canvas { ctx, size in
                            for (base, amp, speed, color) in [
                                (crestY - 8, CGFloat(16), 1.5, Color(hex: 0x74C0FC).opacity(0.45)),
                                (crestY + 12, CGFloat(18), 2.0, Color(hex: 0x339AF0).opacity(0.55)),
                                (crestY + 34, CGFloat(14), 2.4, Color(hex: 0x2EC4B6).opacity(0.65))
                            ] {
                                var p = Path()
                                p.move(to: CGPoint(x: 0, y: size.height))
                                for x in stride(from: 0, through: size.width, by: 6) {
                                    let rel = Double(x / size.width) * .pi * 2.2
                                    let y = base + CGFloat(sin(rel + t * speed)) * amp
                                    p.addLine(to: CGPoint(x: x, y: y))
                                }
                                p.addLine(to: CGPoint(x: size.width, y: size.height))
                                p.closeSubpath()
                                ctx.fill(p, with: .color(color))
                            }
                        }

                        VStack(spacing: -8) {
                            BreatheBuddyView(
                                phase: .holdFull,
                                fullness: 0.72,
                                primaryColor: Color(hex: 0x4CC9F0),
                                secondaryColor: Color(hex: 0x63E6BE),
                                accessory: store.selectedAccessory,
                                size: 96
                            )
                            // Tiny coral surfboard
                            Capsule()
                                .fill(LinearGradient(colors: [Color(hex: 0xFF8787), Color(hex: 0xFFD43B)], startPoint: .leading, endPoint: .trailing))
                                .frame(width: 92, height: 14)
                                .shadow(color: .black.opacity(0.12), radius: 5, y: 3)
                        }
                        .position(x: w * 0.5, y: crestY - 26)
                        .rotationEffect(.degrees(sin(t * 2.0) * 5))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.8), lineWidth: 2))
                }
                .frame(height: 280)
            }

            // Timer & sensation chip
            HStack(spacing: 14) {
                Label(remainingText, systemImage: "timer")
                    .playfulFont(20, .heavy)
                    .foregroundStyle(Color(hex: 0x1864AB))
                    .monospacedDigit()
                Divider().frame(height: 18)
                Text(selectedSensation)
                    .playfulFont(13, .bold)
                    .foregroundStyle(PlayfulTheme.mutedInk)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .tactileCard(radius: 20)

            Spacer(minLength: 4)

            HStack(spacing: 12) {
                Button {
                    isPaused.toggle()
                    lastTick = Date()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        Text(isPaused ? "Resume" : "Pause")
                            .playfulFont(16, .heavy)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle(
                    topColor: Color(hex: 0x339AF0),
                    bottomColor: Color(hex: 0x1864AB),
                    cornerRadius: 20,
                    verticalPadding: 13
                ))

                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        intensityAfter = max(1, intensityBefore - 2)
                        stage = .checkAfter
                    }
                } label: {
                    Text("Done Surfing")
                        .playfulFont(16, .heavy)
                        .foregroundStyle(Color(hex: 0x099268))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.06), radius: 6, y: 3))
                }
                .buttonStyle(SquishCardButtonStyle())
            }
            .padding(.bottom, 10)
        }
    }

    private var afterView: some View {
        VStack(spacing: 18) {
            Spacer()

            BreatheBuddyView(
                phase: .holdFull,
                fullness: 0.88,
                primaryColor: Color(hex: 0x38D9A9),
                secondaryColor: Color(hex: 0xFFE066),
                accessory: store.selectedAccessory,
                size: 118
            )

            Text("You rode the wave.")
                .playfulFont(28, .heavy)
                .foregroundStyle(PlayfulTheme.ink)

            Text("How strong is the urge now? Even noticing a tiny drop trains your brain that cravings pass.")
                .playfulFont(14, .medium)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

            VStack(spacing: 10) {
                HStack {
                    Text("After surfing")
                        .playfulFont(15, .heavy)
                        .foregroundStyle(PlayfulTheme.ink)
                    Spacer()
                    Text("\(intensityAfter)/10")
                        .playfulFont(22, .heavy)
                        .foregroundStyle(Color(hex: 0x099268))
                }
                Slider(value: Binding(
                    get: { Double(intensityAfter) },
                    set: { intensityAfter = Int($0.rounded()) }
                ), in: 1...10, step: 1)
                .tint(Color(hex: 0x2EC4B6))
                HStack {
                    Text("Before: \(intensityBefore)/10")
                        .playfulFont(12, .bold)
                        .foregroundStyle(PlayfulTheme.mutedInk)
                    Spacer()
                    let delta = intensityBefore - intensityAfter
                    Text(delta > 0 ? "Down \(delta) points!" : "You stayed steady")
                        .playfulFont(12, .heavy)
                        .foregroundStyle(delta > 0 ? Color(hex: 0x099268) : Color(hex: 0x1864AB))
                }
            }
            .padding(18)
            .tactileCard(radius: 24)

            Spacer()

            Button {
                store.recordUrgeSurf(
                    durationSeconds: max(20, Int(elapsed)),
                    before: intensityBefore,
                    after: intensityAfter,
                    sensation: selectedSensation
                )
                SoundManager.shared.playCelebration(soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                    stage = .complete
                }
            } label: {
                Text("Save & Grow a Wave Lily")
                    .playfulFont(17, .heavy)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(
                topColor: Color(hex: 0x38D9A9),
                bottomColor: Color(hex: 0x099268),
                cornerRadius: 22,
                verticalPadding: 15
            ))
            .padding(.bottom, 16)
        }
    }

    private var completeView: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                ConfettiBurstView(color: Color(hex: 0x339AF0), count: 22)
                BreatheBuddyView(
                    phase: .holdFull,
                    fullness: 0.94,
                    primaryColor: Color(hex: 0x339AF0),
                    secondaryColor: Color(hex: 0x63E6BE),
                    accessory: store.selectedAccessory,
                    size: 138
                )
            }
            .frame(height: 180)

            Text("Proof you can ride it out")
                .playfulFont(28, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
                .multilineTextAlignment(.center)

            Text(intensityBefore > intensityAfter
                 ? "Your urge dropped from \(intensityBefore)/10 to \(intensityAfter)/10. You earned +5 Calm Drops and planted a Wave Lily."
                 : "You chose to pause instead of react. You earned +5 Calm Drops and planted a Wave Lily.")
                .playfulFont(15, .medium)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 22)

            Spacer()

            Button {
                onClose()
            } label: {
                Text("Back to Getting Better")
                    .playfulFont(17, .heavy)
                    .frame(minWidth: 200)
            }
            .buttonStyle(ChunkyButtonStyle(
                topColor: Color(hex: 0x38D9A9),
                bottomColor: Color(hex: 0x099268),
                cornerRadius: 22,
                verticalPadding: 15
            ))
            .padding(.bottom, 22)
        }
    }
}
