import SwiftUI

extension RecoveryGoal {
    func duration(_ now: Date) -> String {
        guard tracking != .gentle else { return L("Growing at my pace") }
        let anchor = tracking == .cumulative ? gardenStart() : startDate
        if now.timeIntervalSince(anchor) < 60 { return L("Just beginning") }
        let format = DateComponentsFormatter()
        format.unitsStyle = .full
        if !includesTime && Calendar.current.isDate(anchor, inSameDayAs: now) { return L("Just beginning") }
        format.allowedUnits = includesTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day]
        format.maximumUnitCount = 3
        format.zeroFormattingBehavior = .dropAll
        return format.string(from: anchor, to: now) ?? L("Just beginning")
    }
}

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
                    }.padding(.vertical, 5)
                }
            }
        }
        .navigationTitle(L("Journey"))
        .sheet(item: $editing) { GoalEditor(goal: $0) }
    }
}

struct GoalEditor: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State var goal: RecoveryGoal
    @State private var deleting = false
    private var existing: RecoveryGoal? { journal.data.goals.first { $0.id == goal.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(L("Focus"), selection: $goal.category) {
                        ForEach(RecoveryCategory.allCases) { c in
                            Label(L(c.rawValue), systemImage: c.icon).tag(c)
                        }
                    }.onChange(of: goal.category) { _, c in if c.sensitive { goal.mode = .gentle } }
                    TextField(L("Name your journey"), text: $goal.title)
                    Picker(L("Tracking"), selection: Binding(get: { goal.tracking }, set: { goal.mode = $0 })) {
                        ForEach(Tracking.allCases, id: \.self) { Text(L($0.rawValue)).tag($0) }
                    }
                    if goal.category.sensitive {
                        Text(L("Notice acts of care. Symptoms are never failures.")).font(.callout)
                    }
                }
                Section {
                    DatePicker(
                        L("Start"), selection: $goal.startDate, in: ...Date(),
                        displayedComponents: goal.includesTime ? [.date, .hourAndMinute] : [.date])
                    Toggle(L("Include time"), isOn: $goal.includesTime)
                    TextField(L("Private note"), text: $goal.note, axis: .vertical)
                } footer: {
                    Text(L("A date without a time starts at midnight. A past date grows your garden right away."))
                }
                if existing != nil {
                    Button(L("Delete journey"), role: .destructive) { deleting = true }
                        .confirmationDialog(L("Delete this journey and its history?"), isPresented: $deleting) {
                            Button(L("Delete"), role: .destructive) {
                                var copy = journal.data
                                copy.goals.removeAll { $0.id == goal.id }
                                for i in copy.keepsakes.indices where copy.keepsakes[i].goal == goal.id {
                                    copy.keepsakes[i].goal = nil
                                }
                                journal.data = copy
                                dismiss()
                            }
                        }
                }
            }
            .navigationTitle(L(existing == nil ? "New journey" : "Edit journey"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save")) {
                        if let old = existing {
                            goal.preservedStage = old.stage(at: Date())
                            goal.preservedYears = old.years(at: Date())
                        }
                        if !goal.includesTime { goal.startDate = Calendar.current.startOfDay(for: goal.startDate) }
                        if goal.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            goal.title = L(goal.category.rawValue)
                        }
                        journal.put(goal, in: \.goals)
                        journal.selected = goal.id
                        journal.data.welcomed = true
                        dismiss()
                    }
                }
            }
        }
    }
}

struct GoalDetails: View {
    var id: UUID
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var edit: RecoveryGoal?
    @State private var text = ""
    @State private var date = Date()
    @State private var trigger = ""
    @State private var kindness = ""
    @State private var restart = false

    var body: some View {
        if let goal = journal.data.goals.first(where: { $0.id == id }) {
            List {
                Section(L(goal.tracking.rawValue)) {
                    Text(goal.duration(Date())).font(.title.bold())
                    Text(goal.startDate.formatted(date: .long, time: goal.includesTime ? .shortened : .omitted))
                    if !goal.note.isEmpty { Text(goal.note) }
                    if goal.tracking != .gentle && !goal.category.sensitive {
                        LabeledContent(L("Days saved from earlier runs"), value: goal.bankedDays.formatted())
                        LabeledContent(
                            L("Longest run in days"),
                            value: max(goal.longestRunDays, goal.currentDays()).formatted())
                    }
                    Button(L("Show in garden")) {
                        journal.selected = id
                        journal.destination = .garden
                    }
                }
                Section(L("Personal milestones")) {
                    TextField(L("An action, victory or memory"), text: $text, axis: .vertical)
                    DatePicker(L("Date"), selection: $date, in: ...Date())
                    Button(L("Remember this")) {
                        var updated = goal
                        updated.memories = [Memory(date: date, text: text)] + (goal.memories ?? [])
                        journal.put(updated, in: \.goals)
                        text = ""
                    }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(goal.memories ?? []) { m in
                        VStack(alignment: .leading) {
                            Text(m.text)
                            Text(m.date, style: .date).font(.caption)
                        }
                    }
                }
                if ![.anxiety, .depression].contains(goal.category) && goal.tracking != .gentle {
                    DisclosureGroup(L("After a setback")) {
                        Text(
                            L(
                                "Your earlier progress and garden stay with you. You can begin again whenever you choose."
                            ))
                        TextField(L("What came up?"), text: $trigger)
                        TextField(L("Something kind to tell yourself"), text: $kindness)
                        Button(L("Start a new run")) { restart = true }
                            .confirmationDialog(L("Start again from now?"), isPresented: $restart) {
                                Button(L("Start a new run")) {
                                    var updated = goal
                                    updated.restart(at: Date(), trigger: trigger, kindness: kindness)
                                    journal.put(updated, in: \.goals)
                                    trigger = ""
                                    kindness = ""
                                }
                            }
                    }
                }
                ForEach(goal.slips) { slip in
                    VStack(alignment: .leading) {
                        Text(slip.date, style: .date).font(.headline)
                        if let start = slip.previousStart { Text(start, style: .date).font(.caption) }
                        Text(slip.triggerNote)
                        Text(slip.compassionateNote)
                    }
                }
            }
            .navigationTitle(goal.title)
            .toolbar { Button(L("Edit")) { edit = goal } }
            .sheet(
                item: $edit, onDismiss: { if !journal.data.goals.contains(where: { $0.id == id }) { dismiss() } }
            ) {
                GoalEditor(goal: $0)
            }
        }
    }
}
