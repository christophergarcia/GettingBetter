import SwiftUI

struct PracticeView: View {
    let exercise: Exercise
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var start = Date()
    @State private var index = 0
    @State private var flags: [String] = []
    @State private var answers = Array(repeating: "", count: 5)
    @State private var before: Int?
    @State private var after: Int?
    @State private var cycles = 0
    @State private var count = 0
    private var guide: Exercise.Guide { exercise.guide }
    private var staged: Bool { [.urge, .muscles, .ground, .mindful].contains(exercise) }
    private var ready: Bool {
        switch exercise {
        case .plan: !answers[0].isEmpty && !answers[1].isEmpty
        case .letter, .activity: !answers[0].isEmpty
        case .breathe: cycles > 0
        default: true
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label(L(guide.title), systemImage: guide.icon).font(.title2.bold()).foregroundStyle(Color.fern)
                Text(L(guide.intro)).font(.title3)
                Group {
                    if exercise == .breathe {
                        Breathing(cycles: $cycles)
                    } else if exercise == .halt {
                        Choices(options: Array(HALTFlag.allCases.prefix(4)).map(\.rawValue), selected: $flags)
                        ForEach(flags, id: \.self) { flag in Text(L(suggestion(flag))) }
                    } else if staged {
                        sequence
                    } else {
                        if exercise == .letter {
                            ForEach(journal.data.keepsakes.filter { !$0.memorial }) { k in
                                Label(k.name, systemImage: "heart")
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
                        ForEach(guide.prompts.indices, id: \.self) { i in
                            TextField(L(guide.prompts[i]), text: $answers[i], axis: .vertical)
                                .accessibilityIdentifier("answer-\(i)")
                                .lineLimit(exercise == .letter ? 6...20 : 2...8)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }
                if !staged || index == guide.prompts.count - 1 {
                    Button {
                        finish()
                    } label: {
                        Label(L("Save practice"), systemImage: "checkmark.circle.fill").frame(
                            maxWidth: .infinity, minHeight: 32)
                    }.buttonStyle(.borderedProminent).disabled(!ready).accessibilityIdentifier("finish")
                }
                Text(L("Pause or leave at any time. Stop if you feel uncomfortable.")).font(.footnote)
                if let url = URL(string: guide.reference) {
                    Link(L("Source") + " · " + (url.host ?? ""), destination: url)
                }
            }.padding(20)
        }
        .background(Color.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button(L("Exit")) { dismiss() }.accessibilityIdentifier("exit") }
    }

    @ViewBuilder private var sequence: some View {
        if exercise == .urge && index == 0 { Rating(title: L("Before"), level: $before) }
        VStack(alignment: .leading, spacing: 18) {
            ProgressView(value: Double(index + 1), total: Double(guide.prompts.count)).accessibilityLabel(
                L("Progress"))
            Text(L(guide.prompts[index])).font(.title2.bold())
            if exercise == .ground {
                Button {
                    count += 1
                } label: {
                    Label(L("Noticed") + " · " + count.formatted(), systemImage: "plus.circle")
                }
                .disabled(count >= 5 - index)
            }
            if exercise == .urge {
                TextField(L("What I notice"), text: $answers[index], axis: .vertical).textFieldStyle(.roundedBorder)
            }
            if index < guide.prompts.count - 1 {
                HStack {
                    Button(L("Next")) { advance() }.buttonStyle(.borderedProminent).accessibilityIdentifier("next")
                    Button(L("Skip")) { advance() }
                }
            }
        }.panel()
        if exercise == .urge && index == guide.prompts.count - 1 { Rating(title: L("After"), level: $after) }
    }
    private func advance() {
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
    private func finish() {
        var copy = journal.data
        let seconds = max(1, Int(Date().timeIntervalSince(start)))
        let notes = answers.filter { !$0.isEmpty } + flags.map(L)
        if exercise == .urge {
            copy.urgeLogs.insert(
                UrgeSurfLog(
                    id: UUID(), date: Date(), durationSeconds: seconds,
                    intensityBefore: before, intensityAfter: after, bodySensation: notes.joined(separator: "\n")),
                at: 0)
        }
        if exercise == .plan { copy.ifThenPlans.append(IfThenPlan(cue: answers[0], action: answers[1])) }
        copy.recentSessions.insert(
            Practice(
                techniqueRaw: exercise.rawValue, cyclesCompleted: cycles,
                durationSeconds: seconds, reflections: notes), at: 0)
        copy.countsByTechnique[exercise.rawValue, default: 0] += 1
        copy.sessionCount += 1
        copy.totalCycles += cycles
        copy.totalMinutes += seconds / 60
        journal.data = copy
        dismiss()
    }
}

private struct Breathing: View {
    @Binding var cycles: Int
    @Environment(Journal.self) private var journal
    @Environment(\.accessibilityReduceMotion) private var reduce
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
            }
            Stepper(L("Seconds per phase") + " · " + seconds.formatted(), value: $seconds, in: 2...6).disabled(
                running)
            Button(L(running ? "Pause" : "Start")) { running.toggle() }.buttonStyle(.bordered)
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
        }.onDisappear { SoundManager.shared.silencePad() }
    }
}
