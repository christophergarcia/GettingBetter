import SwiftUI

struct Journey: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dynamicTypeSize) private var type
    @State private var editing: RecoveryGoal?

    var body: some View {
        let data = journal.data
        List {
            Section {
                NavigationLink {
                    StoryView()
                } label: {
                    summary(title: "Your story", symbol: "book.pages.fill",
                            metric: "Timeline, capsules and year in review")
                }
                .accessibilityLabel(L("Your story"))
                .accessibilityValue(L("Timeline, capsules and year in review"))
                .accessibilityIdentifier("yourStory")
                NavigationLink {
                    History()
                } label: {
                    summary(title: "Insights", symbol: "chart.xyaxis.line",
                            metric: "Check-ins", count: data.checkIns.count)
                }
                .accessibilityLabel(L("Insights"))
                .accessibilityValue(L("Check-ins") + ", " + data.checkIns.count.formatted())
                NavigationLink {
                    ReflectionView()
                } label: {
                    summary(title: "Weekly reflection", symbol: "calendar", metric: "Last seven days")
                }
                .accessibilityLabel(L("Weekly reflection"))
                .accessibilityValue(L("Last seven days"))
                .accessibilityIdentifier("weeklyReflection")
                NavigationLink {
                    PracticeHistory()
                } label: {
                    summary(title: "Practice history", symbol: "wind",
                            metric: "Sessions", count: data.sessionCount)
                }
                .accessibilityLabel(L("Practice history"))
                .accessibilityValue(L("Sessions") + ", " + data.sessionCount.formatted())
            }

            Section {
                ForEach(data.goals) { goal in
                    NavigationLink {
                        GoalDetails(id: goal.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(goal.title, systemImage: goal.category.icon)
                                .font(.headline).foregroundStyle(Color.fern)
                            Text(goal.duration(Date())).font(.title2.bold())
                            Text(L(goal.tracking.rawValue))
                                .font(.subheadline).foregroundStyle(Color.primary.opacity(0.72))
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 8)
                    }
                }
                Button {
                    editing = RecoveryGoal(title: "", category: .custom)
                } label: {
                    Label(L("Add journey"), systemImage: "plus.circle.fill")
                        .font(.body.weight(.medium))
                        .frame(minHeight: 44)
                }
            } header: {
                Text(L("All journeys")).font(.headline).foregroundStyle(Color.primary)
            }
        }
        .navigationTitle(L("Journey"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .contentMargins(.top, 8, for: .scrollContent)
        .paperList()
        .sheet(item: $editing) { GoalEditor(goal: $0) }
    }

    private func summary(title: String, symbol: String, metric: String, count: Int? = nil) -> some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.fern)
                .frame(minWidth: 44, minHeight: 44)
                .background(Color.fern.opacity(0.1), in: .circle)
            VStack(alignment: .leading, spacing: 3) {
                Text(L(title)).font(.headline)
                Text(L(metric) + (count.map { " · " + $0.formatted() } ?? ""))
                    .font(.subheadline).foregroundStyle(Color.primary.opacity(0.72))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 6)
    }
}

struct GoalEditor: View {
    @Environment(\.appClock) private var clock
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State var goal: RecoveryGoal
    @State private var deleting = false
    @State private var userPickedMode = false
    private var existing: RecoveryGoal? { journal.data.goals.first { $0.id == goal.id } }

    // A standard menu picker truncates its selection when the value and title compete for width.
    private func choice<Value: Hashable, Options: View>(
        _ title: String, value: String, selection: Binding<Value>, @ViewBuilder options: () -> Options
    ) -> some View {
        Menu {
            Picker(title, selection: selection, content: options)
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(title).foregroundStyle(Color.primary)
                    Spacer(minLength: 12)
                    selectedValue(value)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).foregroundStyle(Color.primary)
                    selectedValue(value)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .multilineTextAlignment(.leading)
            .contentShape(.rect)
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    private func selectedValue(_ value: String) -> some View {
        HStack {
            Text(value).fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.up.chevron.down").font(.caption).accessibilityHidden(true)
        }
        .foregroundStyle(Color.fern)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    choice(L("Focus"), value: L(goal.category.rawValue), selection: $goal.category) {
                        ForEach(RecoveryCategory.allCases) { c in
                            Label(L(c.rawValue), systemImage: c.icon).tag(c)
                        }
                    }.onChange(of: goal.category) { _, c in
                        guard !userPickedMode, existing == nil else { return }
                        goal.mode = c.sensitive ? .gentle : nil
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("Journey name (optional)")).font(.subheadline.weight(.medium))
                            .accessibilityHidden(true)
                        TextField(L("Journey name (optional)"), text: $goal.title,
                                  prompt: Text(L(goal.category.rawValue)).foregroundColor(.secondary))
                            .frame(minHeight: 44)
                    }
                    choice(
                        L("Tracking"), value: L(goal.tracking.rawValue),
                        selection: Binding(
                            get: { goal.tracking },
                            set: {
                                userPickedMode = true
                                goal.mode = $0
                            })
                    ) {
                        ForEach(Tracking.allCases, id: \.self) { Text(L($0.rawValue)).tag($0) }
                    }
                    if goal.category.sensitive {
                        Text(L("Notice acts of care. Symptoms are never failures.")).font(.callout)
                    }
                }
                Section {
                    DatePicker(
                        L("Start"), selection: $goal.startDate, in: ...max(Date(), goal.startDate),
                        displayedComponents: goal.includesTime ? [.date, .hourAndMinute] : [.date])
                    .environment(\.locale, clock.locale)
                    Toggle(L("Include time"), isOn: $goal.includesTime)
                    Text(
                        L(journal.space == .garden
                            ? "A date without a time starts at midnight. A past date grows your garden right away."
                            : "A date without a time starts at midnight. Earlier progress counts right away."))
                        .font(.subheadline)
                        .foregroundStyle(Color.primary.opacity(0.78))
                        .fixedSize(horizontal: false, vertical: true)
                    TextField(L("Private note"), text: $goal.note, axis: .vertical)
                }
                if existing != nil {
                    Button(L("Delete journey"), role: .destructive) { deleting = true }
                        .confirmationDialog(
                            L("Delete this journey and its history?"), isPresented: $deleting, titleVisibility: .visible
                        ) {
                            Button(L("Delete"), role: .destructive) {
                                var copy = journal.data
                                copy.goals.removeAll { $0.id == goal.id }
                                for i in copy.keepsakes.indices where copy.keepsakes[i].goal == goal.id {
                                    copy.keepsakes[i].goal = nil
                                }
                                copy.celebrated?.removeAll { $0 == goal.id }
                                journal.data = copy
                                if journal.selected == goal.id { journal.selected = nil }
                                dismiss()
                            }
                        }
                }
            }
            .navigationTitle(L(existing == nil ? "New journey" : "Edit journey"))
            .task {
                // Let the sheet finish presenting before warming RealityKit for the first save.
                guard !journal.data.welcomed, journal.space != .minimal else { return }
                do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                CottageScene.prepareRenderer()
            }
            .paperList()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Cancel"), systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save"), systemImage: "checkmark") {
                        if !goal.includesTime { goal.startDate = Calendar.current.startOfDay(for: goal.startDate) }
                        let trimmed = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
                        goal.title = trimmed.isEmpty ? L(goal.category.rawValue) : trimmed
                        goal.note = goal.note.trimmingCharacters(in: .whitespacesAndNewlines)
                        journal.saveJourney(goal)
                        dismiss()
                    }
                    .labelStyle(.iconOnly)
                    .gardenProminentButton()
                }
            }
        }
    }
}

struct GoalDetails: View {
    @Environment(\.appClock) private var clock
    var id: UUID
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var edit: RecoveryGoal?
    @State private var text = ""
    @State private var date = Date()
    @State private var trigger = ""
    @State private var kindness = ""
    @State private var restart = false

    private var current: RecoveryGoal? { journal.data.goals.first { $0.id == id } }

    var body: some View {
        // Keep the presenter alive while the editor deletes its own goal.
        VStack(spacing: 0) {
            if let goal = current {
                details(goal)
            }
        }
        .onChange(of: current == nil) { _, removed in
            if removed && edit == nil { dismiss() }
        }
        .sheet(item: $edit, onDismiss: { if current == nil { dismiss() } }) {
            GoalEditor(goal: $0)
        }
    }

    private func details(_ goal: RecoveryGoal) -> some View {
            List {
                Section(L(goal.tracking.rawValue)) {
                    Text(goal.duration(Date())).font(.title.bold())
                    Text(goal.includesTime ? goal.startDate.formatted(clock.dateAndTime)
                        : goal.startDate.formatted(date: .long, time: .omitted))
                    if !goal.note.isEmpty { Text(goal.note) }
                    if goal.tracking != .gentle {
                        LabeledContent(L("Days saved from earlier runs"), value: goal.bankedDays.formatted())
                        LabeledContent(
                            L("Longest run in days"),
                            value: max(goal.longestRunDays, goal.currentDays()).formatted())
                    }
                    Button(L(journal.space == .garden ? "Show in garden" : "Show on home screen")) {
                        journal.selected = id
                        journal.destination = .garden
                    }
                }
                Section(L("Personal milestones")) {
                    TextField(L("An action, victory or memory"), text: $text, axis: .vertical)
                    DatePicker(L("Date"), selection: $date, in: ...max(Date(), date))
                        .environment(\.locale, clock.locale)
                    Button(L("Remember this")) {
                        journal.remember(text, on: date, for: id)
                        text = ""
                    }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(goal.memories ?? []) { m in
                        VStack(alignment: .leading) {
                            Text(m.text)
                            Text(m.date.formatted(date: .long, time: .omitted)).font(.caption)
                        }
                    }
                }
                if goal.tracking != .gentle {
                    DisclosureGroup(L("After a setback")) {
                        Text(
                            L(
                                journal.space == .garden
                                    ? "Your earlier progress and garden stay with you. You can begin again whenever you choose."
                                    : "Your earlier progress stays with you. You can begin again whenever you choose."
                            ))
                        TextField(L("What came up?"), text: $trigger)
                        TextField(L("Something kind to tell yourself"), text: $kindness)
                        Button(L("Start a new run")) { restart = true }
                            .confirmationDialog(L("Start again from now?"), isPresented: $restart, titleVisibility: .visible) {
                                Button(L("Start a new run")) {
                                    var updated = goal
                                    updated.restart(
                                        at: Date(),
                                        trigger: trigger.trimmingCharacters(in: .whitespacesAndNewlines),
                                        kindness: kindness.trimmingCharacters(in: .whitespacesAndNewlines))
                                    journal.put(updated, in: \.goals)
                                    trigger = ""
                                    kindness = ""
                                }
                            }
                    }
                }
                ForEach(goal.slips) { slip in
                    VStack(alignment: .leading) {
                        Text(slip.date.formatted(date: .long, time: .omitted)).font(.headline)
                        if let start = slip.previousStart { Text(start.formatted(date: .long, time: .omitted)).font(.caption) }
                        Text(slip.triggerNote)
                        Text(slip.compassionateNote)
                    }
                }
            }
            .navigationTitle(goal.title)
            .paperList()
            .toolbar { Button(L("Edit")) { edit = goal } }
    }
}

private struct ReflectionView: View {
    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar
    @State private var week: WeeklyReflection?

    var body: some View {
        List {
            if let week {
                Section {
                    LabeledContent(L("Check-ins"), value: week.checkIns.formatted())
                    LabeledContent(L("Sessions"), value: week.sessions.formatted())
                    LabeledContent(L("Personal milestones"), value: week.memories.count.formatted())
                } header: {
                    Text((week.start..<week.end).formatted(.interval.day().month()))
                        .font(.headline).foregroundStyle(Color.fern)
                }
                if !week.moods.isEmpty {
                    Section(L("How I felt")) {
                        ForEach(MoodRating.allCases) { mood in
                            if let count = week.moods[mood] {
                                LabeledContent {
                                    Text(count.formatted())
                                } label: {
                                    Label(L(mood.label), systemImage: mood.icon)
                                }
                            }
                        }
                    }
                }
                if !week.memories.isEmpty {
                    Section(L("Personal milestones")) {
                        ForEach(week.memories) { memory in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(memory.date.formatted(date: .abbreviated, time: .omitted))
                                    .font(.subheadline).foregroundStyle(.primary)
                                Text(memory.text)
                            }
                        }
                    }
                }
                if week.checkIns == 0 && week.sessions == 0 && week.memories.isEmpty {
                    Text(L("Your check-ins, practices and memories from the last seven days will appear here."))
                }
            } else {
                ProgressView()
            }
        }
        .paperList()
        .foregroundStyle(.primary)
        .navigationTitle(L("Weekly reflection"))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: journal.data.revision) {
            let snapshot = journal.data
            let calendar = calendar
            let result = await Task.detached {
                WeeklyReflection(snapshot, now: Date(), calendar: calendar)
            }.value
            if !Task.isCancelled { week = result }
        }
    }
}
