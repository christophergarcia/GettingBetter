import Combine
import SwiftUI

struct BreathSessionView: View {
    let technique: TechniqueKind
    let initialPace: PaceOption
    let initialLength: SessionLength
    var store: ProgressStore
    var onClose: () -> Void

    @State private var pace: PaceOption
    @State private var targetSeconds: Int
    @State private var isPaused = false
    @State private var isCompleted = false

    @State private var phaseIndex = 0
    @State private var phaseElapsed: TimeInterval = 0
    @State private var totalElapsed: TimeInterval = 0
    @State private var cyclesCompleted = 0
    @State private var earnedDrops = 0
    @State private var lastTickDate = Date()

    @State private var showBurst = false
    @State private var tickTimer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    init(
        technique: TechniqueKind,
        initialPace: PaceOption,
        initialLength: SessionLength,
        store: ProgressStore,
        onClose: @escaping () -> Void
    ) {
        self.technique = technique
        self.initialPace = initialPace
        self.initialLength = initialLength
        self.store = store
        self.onClose = onClose
        _pace = State(initialValue: initialPace)
        _targetSeconds = State(initialValue: initialLength.rawValue)
    }

    private var phases: [BreathPhase] {
        technique.phases(for: pace)
    }

    private var currentPhase: BreathPhase {
        let list = phases
        guard !list.isEmpty else {
            return BreathPhase(kind: .inhale, duration: 4)
        }
        return list[phaseIndex % list.count]
    }

    private var phaseProgress: CGFloat {
        guard currentPhase.duration > 0 else { return 0 }
        return CGFloat(min(1, max(0, phaseElapsed / currentPhase.duration)))
    }

    private var secondsRemainingInPhase: Int {
        max(1, Int(ceil(max(0, currentPhase.duration - phaseElapsed))))
    }

    private var overallProgress: CGFloat {
        guard targetSeconds > 0 else { return 0 }
        return CGFloat(min(1, totalElapsed / Double(targetSeconds)))
    }

    private var timeRemainingText: String {
        if targetSeconds == 0 {
            let mins = Int(totalElapsed) / 60
            let secs = Int(totalElapsed) % 60
            return String(format: "%d:%02d", mins, secs)
        } else {
            let left = max(0, targetSeconds - Int(totalElapsed))
            let mins = left / 60
            let secs = left % 60
            return String(format: "%d:%02d", mins, secs)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let maxSide = min(proxy.size.width - 48, proxy.size.height * 0.46)
            let visualSide = max(210, min(330, maxSide))

            ZStack {
                AmbientBackdrop(
                    primary: currentPhase.kind.accentColor,
                    secondary: currentPhase.kind.secondaryColor,
                    accent: technique.secondaryColor,
                    intensity: 0.72
                )

                if isCompleted {
                    celebrationView
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else {
                    VStack(spacing: 12) {
                        headerBar

                        if targetSeconds > 0 {
                            progressBar
                        }

                        Spacer(minLength: 4)

                        // Phase label & countdown pill
                        VStack(spacing: 6) {
                            Text(currentPhase.kind.title)
                                .playfulFont(34, .heavy)
                                .foregroundStyle(PlayfulTheme.ink)
                                .id(currentPhase.kind)
                                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                                .animation(.easeInOut(duration: 0.22), value: currentPhase.kind)

                            Text(currentPhase.kind.coachingHint)
                                .playfulFont(14, .semibold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }

                        // Visualizer game stage
                        ZStack {
                            visualizer(side: visualSide)

                            if showBurst {
                                ConfettiBurstView(color: currentPhase.kind.accentColor)
                                    .allowsHitTesting(false)
                            }
                        }

                        // Crisp numeric countdown chip
                        HStack(spacing: 16) {
                            Label("\(secondsRemainingInPhase)s", systemImage: "timer")
                                .playfulFont(20, .heavy)
                                .foregroundStyle(currentPhase.kind.accentColor)
                                .contentTransition(.numericText())

                            Divider().frame(height: 18)

                            Label("Cycle \(cyclesCompleted + 1)", systemImage: "arrow.triangle.2.circlepath")
                                .playfulFont(15, .bold)
                                .foregroundStyle(PlayfulTheme.ink)

                            Divider().frame(height: 18)

                            Label(timeRemainingText, systemImage: "clock.fill")
                                .playfulFont(15, .bold)
                                .foregroundStyle(PlayfulTheme.mutedInk)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .tactileCard(tint: .white.opacity(0.92), radius: 22)

                        Spacer(minLength: 4)

                        controlsBar
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                }
            }
        }
        .onAppear {
            lastTickDate = Date()
            SoundManager.shared.playPhaseCue(
                currentPhase.kind,
                soundEnabled: store.soundEnabled,
                hapticsEnabled: store.hapticsEnabled
            )
        }
        .onDisappear {
            SoundManager.shared.silencePad()
        }
        .onReceive(tickTimer) { now in
            guard !isPaused && !isCompleted else {
                lastTickDate = now
                return
            }
            let dt = min(0.1, max(0, now.timeIntervalSince(lastTickDate)))
            lastTickDate = now
            advance(by: dt)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 10) {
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
            .accessibilityLabel("Close session")

            VStack(spacing: 1) {
                Text(technique.title)
                    .playfulFont(18, .heavy)
                    .foregroundStyle(PlayfulTheme.ink)
                Text(technique.paceLabel(for: pace))
                    .playfulFont(12, .bold)
                    .foregroundStyle(technique.deepTint)
            }
            .frame(maxWidth: .infinity)

            Menu {
                ForEach(PaceOption.allCases) { opt in
                    Button {
                        pace = opt
                        phaseIndex = 0
                        phaseElapsed = 0
                        SoundManager.shared.playPop(step: 2, soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                    } label: {
                        Label("\(opt.rawValue) (\(technique.paceLabel(for: opt)))", systemImage: pace == opt ? "checkmark.circle.fill" : "circle")
                    }
                }
            } label: {
                Text(pace.rawValue)
                    .playfulFont(12, .heavy)
                    .foregroundStyle(technique.deepTint)
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .background(Capsule().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.06), radius: 6, y: 3))
            }
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.75))
                    .frame(height: 10)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [technique.primaryColor, currentPhase.kind.accentColor],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(12, geo.size.width * overallProgress), height: 10)
            }
        }
        .frame(height: 10)
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private func visualizer(side: CGFloat) -> some View {
        switch technique {
        case .box:
            BoxBreathingVisualizer(
                phaseIndex: phaseIndex,
                phaseProgress: phaseProgress,
                phase: currentPhase.kind,
                accessory: store.selectedAccessory,
                side: side
            )
        case .physiologicalSigh:
            PhysiologicalSighVisualizer(
                phase: currentPhase.kind,
                phaseProgress: phaseProgress,
                accessory: store.selectedAccessory,
                side: side
            )
        case .fourSevenEight:
            FourSevenEightVisualizer(
                phase: currentPhase.kind,
                phaseProgress: phaseProgress,
                accessory: store.selectedAccessory,
                side: side
            )
        case .coherent, .grounding, .urgeSurf:
            CoherentBloomVisualizer(
                phase: currentPhase.kind,
                phaseProgress: phaseProgress,
                accessory: store.selectedAccessory,
                side: side
            )
        }
    }

    private var controlsBar: some View {
        HStack(spacing: 14) {
            Button {
                store.soundEnabled.toggle()
                if !store.soundEnabled {
                    SoundManager.shared.silencePad()
                } else {
                    SoundManager.shared.updatePad(for: currentPhase.kind, enabled: true)
                }
            } label: {
                Image(systemName: store.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(PlayfulTheme.ink)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.08), radius: 8, y: 4))
            }
            .buttonStyle(SquishCardButtonStyle())
            .accessibilityLabel(store.soundEnabled ? "Mute audio" : "Unmute audio")

            Button {
                isPaused.toggle()
                if isPaused {
                    SoundManager.shared.silencePad()
                } else {
                    lastTickDate = Date()
                    SoundManager.shared.updatePad(for: currentPhase.kind, enabled: store.soundEnabled)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 18, weight: .bold))
                    Text(isPaused ? "Resume" : "Pause")
                        .playfulFont(18, .heavy)
                }
                .frame(maxWidth: 190)
            }
            .buttonStyle(ChunkyButtonStyle(
                topColor: isPaused ? Color(hex: 0x38D9A9) : technique.primaryColor,
                bottomColor: isPaused ? Color(hex: 0x099268) : technique.deepTint,
                cornerRadius: 22,
                verticalPadding: 14,
                horizontalPadding: 20,
                lipHeight: 5
            ))

            Button {
                finishSession()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Color(hex: 0x099268))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.08), radius: 8, y: 4))
            }
            .buttonStyle(SquishCardButtonStyle())
            .accessibilityLabel("Finish session and save calm drops")
        }
        .padding(.bottom, 6)
    }

    private var celebrationView: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                ConfettiBurstView(color: Color(hex: 0xFFD43B), count: 24)
                BreatheBuddyView(
                    phase: .holdFull,
                    fullness: 0.9,
                    primaryColor: technique.primaryColor,
                    secondaryColor: technique.secondaryColor,
                    accessory: store.selectedAccessory,
                    size: 150
                )
            }
            .frame(height: 200)

            Text("You did it! 🌈")
                .playfulFont(34, .heavy)
                .foregroundStyle(PlayfulTheme.ink)

            Text("Your nervous system just got a lovely breather with \(technique.title).")
                .playfulFont(16, .medium)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            HStack(spacing: 14) {
                statPill(icon: "drop.fill", color: Color(hex: 0x22B8CF), value: "+\(earnedDrops)", label: "Calm Drops")
                statPill(icon: "arrow.triangle.2.circlepath", color: Color(hex: 0x9775FA), value: "\(max(1, cyclesCompleted))", label: "Cycles")
                statPill(icon: "camera.macro", color: Color(hex: 0xFF6B8A), value: "Grew", label: technique.bloomRewardName)
            }
            .padding(.horizontal, 18)

            Spacer()

            HStack(spacing: 14) {
                Button {
                    restartSession()
                } label: {
                    Text("One More")
                        .playfulFont(17, .heavy)
                        .frame(minWidth: 120)
                }
                .buttonStyle(ChunkyButtonStyle(
                    topColor: Color(hex: 0x74C0FC),
                    bottomColor: Color(hex: 0x1971C2),
                    cornerRadius: 20,
                    verticalPadding: 14
                ))

                Button {
                    onClose()
                } label: {
                    Text("Done")
                        .playfulFont(17, .heavy)
                        .frame(minWidth: 120)
                }
                .buttonStyle(ChunkyButtonStyle(
                    topColor: Color(hex: 0x38D9A9),
                    bottomColor: Color(hex: 0x099268),
                    cornerRadius: 20,
                    verticalPadding: 14
                ))
            }
            .padding(.bottom, 26)
        }
    }

    private func statPill(icon: String, color: Color, value: String, label: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(color)
            Text(value)
                .playfulFont(18, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
            Text(label)
                .playfulFont(11, .bold)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .tactileCard(tint: .white.opacity(0.94), radius: 20)
    }

    private func advance(by dt: TimeInterval) {
        totalElapsed += dt
        phaseElapsed += dt

        if phaseElapsed >= currentPhase.duration {
            phaseElapsed -= currentPhase.duration
            let nextIndex = (phaseIndex + 1) % max(1, phases.count)
            if nextIndex == 0 {
                cyclesCompleted += 1
                triggerBurst()
            }
            phaseIndex = nextIndex
            SoundManager.shared.playPhaseCue(
                currentPhase.kind,
                soundEnabled: store.soundEnabled,
                hapticsEnabled: store.hapticsEnabled
            )
        }

        if targetSeconds > 0 && totalElapsed >= Double(targetSeconds) {
            finishSession()
        }
    }

    private func triggerBurst() {
        showBurst = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            showBurst = false
        }
    }

    private func finishSession() {
        guard !isCompleted else { return }
        let drops = max(2, cyclesCompleted + 2)
        earnedDrops = drops
        store.recordCompletion(
            technique: technique,
            cycles: max(1, cyclesCompleted),
            seconds: max(15, Int(totalElapsed)),
            dropsEarned: drops
        )
        SoundManager.shared.playCelebration(
            soundEnabled: store.soundEnabled,
            hapticsEnabled: store.hapticsEnabled
        )
        withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
            isCompleted = true
        }
    }

    private func restartSession() {
        phaseIndex = 0
        phaseElapsed = 0
        totalElapsed = 0
        cyclesCompleted = 0
        isPaused = false
        lastTickDate = Date()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            isCompleted = false
        }
        SoundManager.shared.playPhaseCue(
            currentPhase.kind,
            soundEnabled: store.soundEnabled,
            hapticsEnabled: store.hapticsEnabled
        )
    }
}

struct ConfettiBurstView: View {
    var color: Color
    var count: Int = 14
    @State private var animate = false

    private let palette: [Color] = [
        Color(hex: 0x22B8CF),
        Color(hex: 0xFFD43B),
        Color(hex: 0xFF6B8A),
        Color(hex: 0x9775FA),
        Color(hex: 0x51CF66)
    ]

    var body: some View {
        ZStack {
            ForEach(0..<count, id: \.self) { i in
                let angle = (Double(i) / Double(count)) * 2.0 * Double.pi
                let dist: CGFloat = animate ? CGFloat(90 + (i % 3) * 35) : 12
                Circle()
                    .fill(palette[i % palette.count])
                    .frame(width: i.isMultiple(of: 2) ? 10 : 7, height: i.isMultiple(of: 2) ? 10 : 7)
                    .offset(x: CGFloat(cos(angle)) * dist, y: CGFloat(sin(angle)) * dist)
                    .opacity(animate ? 0 : 0.95)
                    .scaleEffect(animate ? 0.4 : 1.1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.85)) {
                animate = true
            }
        }
    }
}
