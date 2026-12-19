import SwiftUI

struct GroundingStep: Identifiable {
    let id: Int
    let count: Int
    let sense: String
    let prompt: String
    let examples: String
    let icon: String
    let color: Color
    let secondary: Color
}

struct GroundingGameView: View {
    var store: ProgressStore
    var onClose: () -> Void

    private let steps: [GroundingStep] = [
        GroundingStep(
            id: 0, count: 5, sense: "SEE",
            prompt: "Spot 5 things around you",
            examples: "A shadow, a mug, a color, a leaf, a corner of light",
            icon: "eye.fill",
            color: Color(hex: 0x22B8CF), secondary: Color(hex: 0x74C0FC)
        ),
        GroundingStep(
            id: 1, count: 4, sense: "TOUCH",
            prompt: "Notice 4 things you can feel",
            examples: "Feet on the floor, soft fabric, cool air, your phone",
            icon: "hand.raised.fill",
            color: Color(hex: 0xFF6B8A), secondary: Color(hex: 0xFFA8A8)
        ),
        GroundingStep(
            id: 2, count: 3, sense: "HEAR",
            prompt: "Listen for 3 gentle sounds",
            examples: "A fan humming, distant traffic, your own breath",
            icon: "ear.fill",
            color: Color(hex: 0x9775FA), secondary: Color(hex: 0xD0BFFF)
        ),
        GroundingStep(
            id: 3, count: 2, sense: "SMELL",
            prompt: "Notice 2 scents nearby",
            examples: "Soap, tea, fresh air, clean laundry, warm wood",
            icon: "wind",
            color: Color(hex: 0x38D9A9), secondary: Color(hex: 0x8CE99A)
        ),
        GroundingStep(
            id: 4, count: 1, sense: "TASTE",
            prompt: "Notice 1 taste or sip of water",
            examples: "Mint, tea, neutral mouth, or take a tiny sip",
            icon: "sparkles",
            color: Color(hex: 0xFFA94D), secondary: Color(hex: 0xFFD43B)
        )
    ]

    @State private var stepIndex = 0
    @State private var poppedCount = 0
    @State private var totalPopped = 0
    @State private var completed = false
    @State private var startTime = Date()
    @State private var showBurst = false

    private var currentStep: GroundingStep {
        steps[min(stepIndex, steps.count - 1)]
    }

    var body: some View {
        ZStack {
            AmbientBackdrop(
                primary: currentStep.color,
                secondary: currentStep.secondary,
                accent: Color(hex: 0xFFF3BF),
                intensity: 0.68
            )

            if completed {
                doneView
            } else {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        Button {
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

                        Text("5-4-3-2-1 Hunt")
                            .playfulFont(18, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)

                        Spacer()

                        Text("\(totalPopped)/15")
                            .playfulFont(13, .heavy)
                            .foregroundStyle(currentStep.color)
                            .padding(.horizontal, 12)
                            .frame(height: 42)
                            .background(Capsule().fill(.white.opacity(0.92)))
                    }

                    // Step indicator dots
                    HStack(spacing: 8) {
                        ForEach(steps) { step in
                            let isCurrent = step.id == stepIndex
                            let isDone = step.id < stepIndex
                            Capsule()
                                .fill(isDone ? step.color : (isCurrent ? step.color : .white.opacity(0.65)))
                                .frame(width: isCurrent ? 34 : 18, height: 10)
                                .animation(.spring(response: 0.35, dampingFraction: 0.72), value: stepIndex)
                        }
                    }

                    Spacer(minLength: 4)

                    // Prompt card
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: currentStep.icon)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(currentStep.color))
                            Text("\(currentStep.count) TO \(currentStep.sense)")
                                .playfulFont(14, .heavy)
                                .foregroundStyle(currentStep.color)
                        }

                        Text(currentStep.prompt)
                            .playfulFont(28, .heavy)
                            .foregroundStyle(PlayfulTheme.ink)
                            .multilineTextAlignment(.center)

                        Text(currentStep.examples)
                            .playfulFont(14, .medium)
                            .foregroundStyle(PlayfulTheme.mutedInk)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .padding(20)
                    .tactileCard(tint: .white.opacity(0.93), radius: 28)

                    // Poppable gem bubbles grid!
                    ZStack {
                        HStack(spacing: 12) {
                            ForEach(0..<currentStep.count, id: \.self) { idx in
                                let isPopped = idx < poppedCount
                                Button {
                                    guard !isPopped else { return }
                                    popBubble()
                                } label: {
                                    ZStack {
                                        Circle()
                                            .fill(
                                                isPopped
                                                    ? LinearGradient(colors: [Color(hex: 0x38D9A9), Color(hex: 0x8CE99A)], startPoint: .top, endPoint: .bottom)
                                                    : LinearGradient(colors: [currentStep.color, currentStep.secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
                                            )
                                            .frame(width: bubbleSize(count: currentStep.count), height: bubbleSize(count: currentStep.count))
                                            .shadow(color: (isPopped ? Color(hex: 0x38D9A9) : currentStep.color).opacity(0.35), radius: 10, y: 5)
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(.white.opacity(0.75), lineWidth: 2.5)
                                            )

                                        if isPopped {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 24, weight: .black))
                                                .foregroundStyle(.white)
                                        } else {
                                            Text("\(idx + 1)")
                                                .playfulFont(22, .heavy)
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .scaleEffect(isPopped ? 0.88 : 1.0)
                                    .animation(.spring(response: 0.3, dampingFraction: 0.55), value: isPopped)
                                }
                                .buttonStyle(SquishCardButtonStyle())
                                .accessibilityLabel(isPopped ? "Found \(idx + 1)" : "Tap when you find item \(idx + 1)")
                            }
                        }

                        if showBurst {
                            ConfettiBurstView(color: currentStep.color, count: 16)
                                .allowsHitTesting(false)
                        }
                    }
                    .padding(.vertical, 12)

                    Text(poppedCount < currentStep.count ? "Tap a bubble as you notice each one" : "Lovely! Moving to next sense…")
                        .playfulFont(13, .bold)
                        .foregroundStyle(PlayfulTheme.mutedInk)

                    Spacer(minLength: 4)

                    BreatheBuddyView(
                        phase: poppedCount == currentStep.count ? .holdFull : .inhale,
                        fullness: CGFloat(totalPopped) / 15.0,
                        primaryColor: currentStep.color,
                        secondaryColor: currentStep.secondary,
                        accessory: store.selectedAccessory,
                        size: 98
                    )
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
        }
    }

    private func bubbleSize(count: Int) -> CGFloat {
        switch count {
        case 5: return 58
        case 4: return 66
        case 3: return 74
        case 2: return 82
        default: return 92
        }
    }

    private func popBubble() {
        poppedCount += 1
        totalPopped += 1
        SoundManager.shared.playPop(
            step: totalPopped,
            soundEnabled: store.soundEnabled,
            hapticsEnabled: store.hapticsEnabled
        )

        if poppedCount >= currentStep.count {
            showBurst = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                showBurst = false
                if stepIndex + 1 < steps.count {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                        stepIndex += 1
                        poppedCount = 0
                    }
                } else {
                    let secs = max(20, Int(Date().timeIntervalSince(startTime)))
                    store.recordCompletion(technique: .grounding, cycles: 1, seconds: secs, dropsEarned: 5)
                    SoundManager.shared.playCelebration(soundEnabled: store.soundEnabled, hapticsEnabled: store.hapticsEnabled)
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                        completed = true
                    }
                }
            }
        }
    }

    private var doneView: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                ConfettiBurstView(color: Color(hex: 0xFFA94D), count: 24)
                BreatheBuddyView(
                    phase: .holdFull,
                    fullness: 0.95,
                    primaryColor: Color(hex: 0xFFA94D),
                    secondaryColor: Color(hex: 0xFFD43B),
                    accessory: store.selectedAccessory,
                    size: 146
                )
            }
            .frame(height: 190)

            Text("Right Here, Right Now 🌻")
                .playfulFont(30, .heavy)
                .foregroundStyle(PlayfulTheme.ink)
                .multilineTextAlignment(.center)

            Text("You grounded all 5 senses and earned +5 Calm Drops.")
                .playfulFont(16, .medium)
                .foregroundStyle(PlayfulTheme.mutedInk)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Spacer()

            Button {
                onClose()
            } label: {
                Text("Back to Getting Better")
                    .playfulFont(18, .heavy)
                    .frame(minWidth: 180)
            }
            .buttonStyle(ChunkyButtonStyle(
                topColor: Color(hex: 0x38D9A9),
                bottomColor: Color(hex: 0x099268),
                cornerRadius: 22,
                verticalPadding: 15
            ))
            .padding(.bottom, 26)
        }
    }
}
