import SwiftUI

struct Tools: View {
    @Environment(Journal.self) private var journal
    @State private var relax = false

    var body: some View {
        List {
            Button {
                relax = true
            } label: {
                RelaxBanner(space: journal.space)
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            ForEach(Exercise.Group.allCases, id: \.self) { group in
                Section {
                    ForEach(group.practices) { item in
                        NavigationLink {
                            PracticeView(exercise: item)
                        } label: {
                            HStack(spacing: 14) {
                                PracticeIcon(exercise: item)
                                Text(L(item.guide.title))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(minHeight: 46)
                        }
                        .listRowInsets(EdgeInsets(top: 7, leading: 20, bottom: 7, trailing: 20))
                        .accessibilityIdentifier(item.id)
                    }
                } header: {
                    Text(L(group.rawValue))
                        .font(.headline).foregroundStyle(Color.primary)
                        .fixedSize(horizontal: false, vertical: true)
                } footer: {
                    if group == .reflection {
                        Text(L("Optional self-help. These tools cannot diagnose, replace care or respond to an emergency."))
                            .foregroundStyle(Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            NavigationLink {
                TimeCapsulesView()
            } label: {
                Label(L("Time capsules"), systemImage: "envelope.fill")
            }
            NavigationLink {
                PracticeHistory()
            } label: {
                Label(L("Practice history"), systemImage: "clock.arrow.circlepath")
            }
        }
        .navigationTitle(L("Tools"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .contentMargins(.top, 8, for: .scrollContent)
        .paperList()
        .fullScreenCover(isPresented: $relax) { Relax() }
    }
}

private struct RelaxBanner: View {
    let space: HomeSpace
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let title = L(space == .garden ? "Relax in the garden" : "Relax")
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.headline)
                Text(title)
                    .font(.title3.bold())
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 18)
            .padding(.leading, 20)
            .foregroundStyle(Color.fern)
            Spacer(minLength: 0)
            if !type.isAccessibilitySize {
                SpaceArt(space: space)
                    .frame(width: 134, height: 94)
                    .clipShape(.rect(cornerRadius: 16))
                    .padding(12)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color.fern.opacity(Holiday.Palette.bannerTint), in: .rect(cornerRadius: 24))
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}

/// A practice uses the same mark in Tools, Support and the exercise itself.
struct PracticeIcon: View {
    var exercise: Exercise
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .body) private var size = 36.0

    @Environment(\.homeSpace) private var space
    @Environment(\.holiday) private var holiday

    private var ink: Color {
        let dark = scheme == .dark
        let palette = space.palette(holiday: holiday, dark: dark)
        return Color(hex: palette.practiceInk(exercise, dark: dark))
    }

    var body: some View {
        Image(systemName: exercise.guide.icon)
            .font(.body.weight(.semibold))
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background(ink.opacity(Holiday.Palette.practiceTint), in: .circle)
            .accessibilityHidden(true)
    }
}

struct PracticeHistory: View {
    @Environment(\.appClock) private var clock
    @Environment(Journal.self) private var journal
    @State private var feedback: [Exercise: PracticeFeedback] = [:]
    var body: some View {
        List {
            if !feedback.isEmpty {
                Section(L("Times marked helpful / rated sessions")) {
                    ForEach(Exercise.allCases) { exercise in
                        if let result = feedback[exercise] {
                            let score = result.helpful.formatted() + " / " + result.rated.formatted()
                            LabeledContent(L(exercise.guide.title), value: score)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(L(exercise.guide.title))
                                .accessibilityValue(score)
                                .accessibilityIdentifier("feedback-" + exercise.rawValue)
                        }
                    }
                }
            }
            LabeledContent(L("Sessions"), value: journal.data.sessionCount.formatted())
            ForEach(journal.data.recentSessions) { session in
                let title =
                    Exercise(rawValue: session.techniqueRaw)?.guide.title
                    ?? (session.techniqueRaw == "grounding" ? "Sensory grounding" : "Guided breathing")
                DisclosureGroup {
                    Text(session.date.formatted(clock.time))
                    Text(Duration.seconds(session.durationSeconds).formatted())
                    ForEach((session.reflections ?? []).indices, id: \.self) { index in
                        let note = session.reflections?[index] ?? ""
                        if !note.isEmpty { Text(note) }
                    }
                } label: {
                    VStack(alignment: .leading) {
                        Text(L(title)).font(.headline)
                        Text(session.date.formatted(date: .long, time: .omitted))
                    }
                }
            }
            Section(L("Urge surfing")) {
                ForEach(journal.data.urgeLogs) { log in
                    VStack(alignment: .leading) {
                        Text(log.date.formatted(date: .long, time: .omitted))
                        Text(
                            (log.intensityBefore?.formatted() ?? "–") + " → "
                                + (log.intensityAfter?.formatted() ?? "–"))
                        if !log.bodySensation.isEmpty { Text(log.bodySensation) }
                    }
                }
            }
        }
        .task(id: journal.data.revision) {
            let sessions = journal.data.recentSessions
            let totals = await Task.detached { PracticeFeedback.totals(sessions) }.value
            if !Task.isCancelled { feedback = totals }
        }
        .navigationTitle(L("Practice history"))
            .paperList()
    }
}
