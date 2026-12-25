import SwiftUI

struct Tools: View {
    @Environment(Journal.self) private var journal
    @State private var relax = false
    var body: some View {
        List {
            Button {
                relax = true
            } label: {
                Label(L(journal.space == .garden ? "Relax in the garden" : "Relax"), systemImage: journal.space.icon)
            }
            Section {
                ForEach(Exercise.allCases) { item in
                    NavigationLink {
                        PracticeView(exercise: item)
                    } label: {
                        Label(L(item.guide.title), systemImage: item.guide.icon).padding(.vertical, 6)
                    }.accessibilityIdentifier(item.id)
                }
            } footer: {
                Text(L("Optional self-help. These tools cannot diagnose, replace care or respond to an emergency."))
            }
            NavigationLink(L("Practice history")) { PracticeHistory() }
        }.navigationTitle(L("Tools"))
            .paperList()
            .fullScreenCover(isPresented: $relax) { Relax() }
    }
}

struct PracticeHistory: View {
    @Environment(\.appClock) private var clock
    @Environment(Journal.self) private var journal
    var body: some View {
        List {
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
        }.navigationTitle(L("Practice history"))
            .paperList()
    }
}
