import Charts
import SwiftUI

struct Choices: View {
    var options: [String]
    @Binding var selected: [String]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 123))], spacing: 6) {
            ForEach(options, id: \.self) { name in
                let active = selected.contains(name)
                Button {
                    if active { selected.removeAll { $0 == name } } else { selected.append(name) }
                } label: {
                    Label(L(name), systemImage: active ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.horizontal, 8)
                        .background(Color.fern.opacity(active ? 0.18 : 0.045), in: .rect(cornerRadius: 14))
                }.buttonStyle(.borderless).accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }
}

struct Rating: View {
    var title: String
    @Binding var level: Int?
    var body: some View {
        VStack(alignment: .leading) {
            Text(title).font(.headline)
            if let level {
                HStack {
                    Text(level.formatted()).bold().monospacedDigit()
                    Slider(
                        value: Binding(get: { Double(level) }, set: { self.level = Int($0.rounded()) }),
                        in: 0...10, step: 1
                    )
                    .accessibilityLabel(title)
                    Button(L("Clear")) { self.level = nil }.buttonStyle(.borderless)
                }
            } else {
                Button(L("Rate from 0 to 10")) { level = 5 }.frame(minHeight: 44).buttonStyle(.borderless)
            }
        }
    }
}

struct CheckInSheet: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var mood: MoodRating?
    @State private var emotions: [String] = []
    @State private var flags: [String] = []
    @State private var urge: Int?
    @State private var note = ""
    @State private var influence = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(L("How does this moment feel?")).font(.title2.bold())
                    Text(L("Skip any question. Come back as often as you like.")).foregroundStyle(.secondary)
                    HStack {
                        ForEach(MoodRating.allCases) { m in
                            Button {
                                mood = mood == m ? nil : m
                            } label: {
                                ZStack {
                                    ForEach(0..<3, id: \.self) { i in
                                        Ellipse().fill(m.color.opacity(0.55)).frame(width: 42, height: 28)
                                            .rotationEffect(.degrees(60 * Double(i)))
                                    }
                                    Image(systemName: mood == m ? "checkmark" : m.icon).foregroundStyle(.black)
                                }.frame(maxWidth: .infinity, minHeight: 48)
                            }.accessibilityLabel(L(m.label)).accessibilityIdentifier("mood-\(m.rawValue)")
                                .accessibilityAddTraits(mood == m ? .isSelected : [])
                        }
                    }
                    HStack {
                        Text(L("Unpleasant"))
                        Spacer()
                        if let mood { Text(L(mood.label)).bold() }
                        Spacer()
                        Text(L("Pleasant"))
                    }.font(.caption)
                    Choices(
                        options: [
                            "Sad", "Afraid", "Calm", "Hopeful", "Proud", "Grateful", "Frustrated", "Relieved",
                        ], selected: $emotions)
                    Rating(title: L("Urge intensity"), level: $urge)
                    Text(L("What’s influencing you?")).font(.headline)
                    Choices(options: HALTFlag.allCases.map(\.rawValue), selected: $flags)
                    TextField(L("Other influences or triggers"), text: $influence, axis: .vertical)
                    TextField(L("A small win or a note"), text: $note, axis: .vertical)
                }.padding(20).textFieldStyle(.roundedBorder)
            }.background(Color.paper)
                .navigationTitle(L("Check in")).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L("Save")) {
                            let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
                            let trimmedInfluence = influence.trimmingCharacters(in: .whitespacesAndNewlines)
                            journal.data.checkIns.insert(
                                DailyCheckIn(
                                    id: UUID(), date: Date(), mood: mood,
                                    urgeLevel: urge, haltFlags: flags.compactMap(HALTFlag.init(rawValue:)),
                                    gratitudeNote: trimmedNote, emotions: emotions, influence: trimmedInfluence), at: 0)
                            dismiss()
                        }.accessibilityIdentifier("saveCheck")
                            .disabled(
                                mood == nil && emotions.isEmpty && flags.isEmpty && urge == nil
                                    && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    && influence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }
    }
}

struct History: View {
    @Environment(Journal.self) private var journal
    @State private var date = Date()
    private var entries: [DailyCheckIn] { journal.data.checkIns.sorted { $0.date > $1.date } }
    private var day: [DailyCheckIn] { entries.filter { Calendar.current.isDate($0.date, inSameDayAs: date) } }
    var body: some View {
        let stats = Insights(entries: entries)
        List {
            Section(L("Mood over time")) {
                if entries.contains(where: { $0.mood != nil }) {
                    Chart(entries.prefix(60)) { item in
                        if let mood = item.mood {
                            PointMark(x: .value(L("Date"), item.date), y: .value(L("Mood"), mood.rawValue))
                                .accessibilityLabel(L(mood.label))
                        }
                    }.chartYScale(domain: 1...5).frame(height: 170)
                    Text(L("1 is unpleasant. 5 is pleasant. Up to 60 recent entries.")).font(.caption)
                }
                if let c = stats.comparison {
                    LabeledContent(L("Last five ratings"), value: c.recent.formatted())
                    LabeledContent(L("Previous five"), value: c.previous.formatted())
                } else {
                    Text(L("After ten mood ratings you can compare your two latest groups of five."))
                }
                if let flag = stats.association {
                    Text(L("Average urge ratings were higher with this influence") + " · " + L(flag.rawValue))
                    Text(L("This is an association in your entries. Many things could play a part."))
                    Text(
                        L(
                            flag == .lonely
                                ? "Consider a check-in with someone you trust."
                                : "Would a pause to check your needs help?"))
                }
            }
            Section(L("Check-in history")) {
                DatePicker(L("Date"), selection: $date, in: ...max(Date(), date), displayedComponents: .date).datePickerStyle(
                    .graphical)
                LabeledContent(L("Entries"), value: day.count.formatted()).accessibilityIdentifier("entries")
                ForEach(day) { e in
                    let tags = ((e.emotions ?? []) + e.haltFlags.map(\.rawValue)).map(L).joined(separator: ", ")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(e.date, style: .time).font(.headline)
                        if let m = e.mood { Text(L(m.label)) }
                        if let level = e.urgeLevel { Text(L("Urge intensity") + " · " + level.formatted()) }
                        if !tags.isEmpty { Text(tags) }
                        if let influence = e.influence, !influence.isEmpty { Text(influence) }
                        if !e.gratitudeNote.isEmpty { Text(e.gratitudeNote) }
                    }
                }
            }
        }.navigationTitle(L("Insights"))
    }
}
