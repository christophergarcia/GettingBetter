import SwiftUI

struct PracticeView: View {
    let exercise: Exercise
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var activeSince: Date? = Date()
    @State private var accumulatedSeconds: TimeInterval = 0
    @Environment(\.dynamicTypeSize) private var type
    @AccessibilityFocusState private var promptFocused: Bool
    @State private var index = 0
    @State private var flags: [String] = []
    @State private var answers: [String]
    @State private var helped: Bool?
    @State private var saved = false
    @State private var before: Int?
    @State private var after: Int?
    @State private var cycles = 0
    @State private var count = 0
    init(exercise: Exercise) {
        self.exercise = exercise
        _answers = State(initialValue: Array(repeating: "", count: exercise.guide.prompts.count))
    }
    private var guide: Exercise.Guide { exercise.guide }
    private var staged: Bool { [.urge, .muscles, .ground, .mindful].contains(exercise) }
    private var ready: Bool {
        switch exercise {
        case .plan: answers.count >= 2 && answers.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        case .letter, .activity: answers.first?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        case .breathe: cycles > 0
        default: true
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                let layout = type.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    PracticeIcon(exercise: exercise)
                    Text(L(guide.title)).font(.title.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(L(guide.intro)).font(.title3)
                Group {
                    if exercise == .breathe {
                        Breathing(cycles: $cycles)
                    } else if exercise == .halt {
                        VStack(alignment: .leading, spacing: 12) {
                            Choices(options: Array(HALTFlag.allCases.prefix(4)).map(\.rawValue), selected: $flags)
                            ForEach(flags, id: \.self) { flag in
                                Text(L(suggestion(flag)))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }.panel()
                    } else if staged {
                        sequence
                    } else {
                        if exercise == .letter {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(journal.data.keepsakes.filter { !$0.memorial }) { k in
                                    Label(k.name, systemImage: "heart")
                                }
                            }
                        }
                        if exercise == .activity {
                            Menu(L("Ideas")) {
                                ForEach(["Step outside", "Play a favorite song", "Message someone"], id: \.self) {
                                    idea in
                                    Button(L(idea)) { answers[0] = L(idea) }
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(guide.prompts.indices, id: \.self) { i in
                                TextField(L(guide.prompts[i]), text: $answers[i], axis: .vertical)
                                    .accessibilityIdentifier("answer-\(i)")
                                    .lineLimit(exercise == .letter ? 6...20 : 2...8)
                                    .roundedInput()
                            }
                        }.panel()
                    }
                }
                if !staged || index == guide.prompts.count - 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L("Did this help? (Optional)")).font(.headline)
                        layout {
                            feedback(true, L("Yes"))
                            feedback(false, L("No"))
                        }
                    }
                    Button {
                        finish()
                    } label: {
                        Label(L("Save practice"), systemImage: "checkmark.circle.fill").frame(
                            maxWidth: .infinity, minHeight: 48)
                    }.gardenProminentButton().disabled(!ready || saved).accessibilityIdentifier("finish")
                }
                Text(L("Pause or leave at any time. Stop if you feel uncomfortable.")).font(.footnote)
                if let url = URL(string: guide.reference) {
                    Link(destination: url) {
                        Text(L("Source") + " · " + (url.host ?? "")).frame(minHeight: 44)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .paperNavBar()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button(L("Exit")) { dismiss() }.accessibilityIdentifier("exit") }
        .onAppear {
            if phase == .active && activeSince == nil { activeSince = Date() }
        }
        .onChange(of: phase) { _, state in
            if state == .active {
                if activeSince == nil { activeSince = Date() }
            } else if let since = activeSince {
                accumulatedSeconds += max(0, Date().timeIntervalSince(since))
                activeSince = nil
            }
        }
    }

    @ViewBuilder private var sequence: some View {
        let step = index
        if exercise == .urge && index == 0 { Rating(title: L("Before"), level: $before).panel() }
        VStack(alignment: .leading, spacing: 18) {
            ProgressView(value: Double(index + 1), total: Double(guide.prompts.count)).accessibilityLabel(
                L("Progress"))
            Text(L(guide.prompts[index])).font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($promptFocused)
                .onChange(of: index) { promptFocused = true }
            if exercise == .ground {
                Button {
                    guard step == index && count < guide.prompts.count - step else { return }
                    count += 1
                } label: {
                    Label(L("Noticed") + " · " + count.formatted(), systemImage: "plus.circle")
                        .frame(minHeight: 44)
                }
                .disabled(count >= guide.prompts.count - index)
            }
            if exercise == .urge {
                TextField(L("What I notice"), text: $answers[index], axis: .vertical).roundedInput()
            }
            if index < guide.prompts.count - 1 {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { controls(step) }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 8) { controls(step) }
                }
            }
        }.panel()
        if exercise == .urge && index == guide.prompts.count - 1 { Rating(title: L("After"), level: $after).panel() }
    }
    @ViewBuilder private func controls(_ step: Int) -> some View {
        Button { advance(from: step) } label: { Text(L("Next")).frame(minWidth: 60, minHeight: 26) }
            .gardenProminentButton().controlSize(.large).buttonBorderShape(.capsule)
            .accessibilityIdentifier("next")
        Button { advance(from: step) } label: { Text(L("Skip")).frame(minWidth: 44, minHeight: 44) }
    }

    private func advance(from step: Int) {
        // Two queued taps from one screen must never move beyond the final prompt.
        guard index == step, step + 1 < guide.prompts.count else { return }
        index += 1
        count = 0
    }
    private func suggestion(_ flag: String) -> String {
        switch flag {
        case "Hungry": "Is there nourishment you’d like right now?"
        case "Angry": "Could you give yourself some space?"
        case "Lonely": "Would you like to reach out to someone?"
        default: "Is there a way to make room for rest?"
        }
    }
    private func feedback(_ value: Bool, _ label: String) -> some View {
        Button {
            helped = helped == value ? nil : value
        } label: {
            Label(label, systemImage: helped == value ? "checkmark.circle.fill" : "circle")
                .frame(minWidth: 64, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityAddTraits(helped == value ? .isSelected : [])
        .accessibilityIdentifier(value ? "helpedYes" : "helpedNo")
    }

    private func finish() {
        guard ready, !saved else { return }
        saved = true
        var copy = journal.data
        let activeExtra = activeSince.map { max(0, Date().timeIntervalSince($0)) } ?? 0
        let seconds = max(1, Int(accumulatedSeconds + activeExtra))
        let trimmedAnswers = answers.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let notes = trimmedAnswers.filter { !$0.isEmpty } + flags.map(L)
        if exercise == .urge {
            copy.urgeLogs.insert(
                UrgeSurfLog(
                    id: UUID(), date: Date(), durationSeconds: seconds,
                    intensityBefore: before, intensityAfter: after, bodySensation: notes.joined(separator: "\n")),
                at: 0)
        }
        if exercise == .plan { copy.ifThenPlans.append(IfThenPlan(cue: trimmedAnswers[0], action: trimmedAnswers[1])) }
        copy.recentSessions.insert(
            Practice(
                techniqueRaw: exercise.rawValue, cyclesCompleted: cycles,
                durationSeconds: seconds, reflections: notes, helped: helped), at: 0)
        // Preserve new sessions even when an imported aggregate counter is already at its limit.
        copy.countsByTechnique[exercise.rawValue] = Archive.increment(copy.countsByTechnique[exercise.rawValue] ?? 0)
        copy.sessionCount = Archive.increment(copy.sessionCount)
        copy.totalCycles = Archive.increment(copy.totalCycles, by: cycles)
        copy.totalMinutes = Archive.increment(copy.totalMinutes, by: seconds / 60)
        journal.data = copy
        dismiss()
    }
}

private struct Breathing: View {
    @Binding var cycles: Int
    @Environment(Journal.self) private var journal
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var seconds = 4
    @State private var running = false
    @State private var inhale = false
    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle().fill(Color.fern.opacity(0.14)).frame(width: 180, height: 180)
                    .scaleEffect(inhale || reduce || journal.data.quiet ? 1 : 0.55)
                    .animation(
                        reduce || journal.data.quiet ? nil : .easeInOut(duration: Double(seconds)), value: inhale)
                Text(L(!running ? "Ready" : inhale ? "Breathe in" : "Breathe out")).font(.headline)
                    .multilineTextAlignment(.center)
            }
            Stepper(L("Seconds per phase") + " · " + seconds.formatted(), value: $seconds, in: 2...6).disabled(
                running)
            Button(L(running ? "Pause" : "Start")) { running.toggle() }.buttonStyle(.bordered).controlSize(.large)
        }
        .task(id: running) {
            guard running else {
                SoundManager.shared.silencePad()
                return
            }
            inhale = false
            while !Task.isCancelled {
                inhale.toggle()
                let label = L(inhale ? "Breathe in" : "Breathe out")
                if UIAccessibility.isVoiceOverRunning {
                    UIAccessibility.post(notification: .announcement, argument: label)
                }
                SoundManager.shared.playPhaseCue(
                    inhale ? .inhale : .exhale, soundEnabled: journal.data.soundEnabled,
                    hapticsEnabled: journal.data.hapticsEnabled)
                do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
                if !inhale { cycles += 1 }
            }
        }
        .onChange(of: phase) { _, state in if state != .active { running = false } }
        .onDisappear {
            running = false
            SoundManager.shared.silencePad()
        }
    }
}
