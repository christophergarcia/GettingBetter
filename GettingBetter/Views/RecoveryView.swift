import SwiftUI

struct Journey: View {
    @Environment(Journal.self) private var journal
    @State private var editing: RecoveryGoal?
    var body: some View {
        List {
            NavigationLink {
                History()
            } label: {
                Label(L("Insights"), systemImage: "chart.xyaxis.line")
            }
            Button {
                editing = RecoveryGoal(title: "", category: .custom)
            } label: {
                Label(L("Add journey"), systemImage: "plus.circle.fill")
            }
            ForEach(journal.data.goals) { goal in
                NavigationLink {
                    GoalDetails(id: goal.id)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(goal.title, systemImage: goal.category.icon).font(.headline)
                        Text(goal.duration(Date())).foregroundStyle(Color.fern)
                        Text(L(goal.tracking.rawValue)).foregroundStyle(.secondary).font(.subheadline)
                    }.padding(.vertical, 6)
                }
            }
        }
        .navigationTitle(L("Journey"))
        .paperList()
        .sheet(item: $editing) { GoalEditor(goal: $0) }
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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(L("Focus"), selection: $goal.category) {
                        ForEach(RecoveryCategory.allCases) { c in
                            Label(L(c.rawValue), systemImage: c.icon).tag(c)
                        }
                    }.onChange(of: goal.category) { _, c in
                        guard !userPickedMode, existing == nil else { return }
                        goal.mode = c.sensitive ? .gentle : nil
                    }
                    TextField(L("Name your journey"), text: $goal.title)
                    Picker(
                        L("Tracking"),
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
                    TextField(L("Private note"), text: $goal.note, axis: .vertical)
                } footer: {
                    Text(
                        L(journal.space == .garden
                            ? "A date without a time starts at midnight. A past date grows your garden right away."
                            : "A date without a time starts at midnight. Earlier progress counts right away."))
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
            .paperList()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save")) {
                        if !goal.includesTime { goal.startDate = Calendar.current.startOfDay(for: goal.startDate) }
                        let trimmed = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
                        goal.title = trimmed.isEmpty ? L(goal.category.rawValue) : trimmed
                        goal.note = goal.note.trimmingCharacters(in: .whitespacesAndNewlines)
                        journal.saveJourney(goal)
                        dismiss()
                    }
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
                        var updated = goal
                        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        updated.memories = [Memory(date: date, text: trimmed)] + (goal.memories ?? [])
                        journal.put(updated, in: \.goals)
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
