import Charts
import SwiftUI

private struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    struct Cache {
        var sizes: [CGSize] = []
    }

    func makeCache(subviews: Subviews) -> Cache {
        Cache(sizes: subviews.map { $0.sizeThatFits(.unspecified) })
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache.sizes = subviews.map { $0.sizeThatFits(.unspecified) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        if cache.sizes.count != subviews.count {
            cache.sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        }
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for size in cache.sizes {
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            usedWidth = max(usedWidth, x + size.width)
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: proposal.width ?? usedWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        if cache.sizes.count != subviews.count {
            cache.sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        }
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for (view, size) in zip(subviews, cache.sizes) {
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}

struct Choices: View {
    var options: [String]
    @Binding var selected: [String]
    var body: some View {
        ChipFlow(spacing: 7) {
            ForEach(options, id: \.self) { name in
                let active = selected.contains(name)
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        if active { selected.removeAll { $0 == name } } else { selected.append(name) }
                    }
                } label: {
                    Text(L(name))
                        .font(.subheadline.weight(active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.paper : .primary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .frame(minHeight: 38)
                        .background(
                            active ? Color.fern : Color.fern.opacity(0.08),
                            in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Rating: View {
    var title: String
    @Binding var level: Int?
    @State private var sliderValue: Double = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                if let level {
                    Text(level.formatted())
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(Color.fern)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    Button(L("Clear")) {
                        withAnimation(.snappy(duration: 0.2)) {
                            self.level = nil
                            sliderValue = 5
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .transition(.opacity)
                } else {
                    Text(L("Rate from 0 to 10"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Slider(
                value: Binding(
                    get: { level.map(Double.init) ?? sliderValue },
                    set: { newValue in
                        let rounded = Int(newValue.rounded())
                        sliderValue = Double(rounded)
                        if level != rounded {
                            withAnimation(.snappy(duration: 0.18)) {
                                level = rounded
                            }
                        }
                    }),
                in: 0...10,
                step: 1,
                onEditingChanged: { editing in
                    if editing && level == nil {
                        withAnimation(.snappy(duration: 0.18)) {
                            level = Int(sliderValue.rounded())
                        }
                    }
                }
            )
            .tint(level == nil ? Color.secondary.opacity(0.28) : Color.fern)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.fern.opacity(0.045), in: .capsule)
            .accessibilityLabel(title)
            .accessibilityValue(level.map { $0.formatted() } ?? L("Rate from 0 to 10"))
        }
    }
}

private extension View {
    @ViewBuilder func fixedCheckInToolbar() -> some View {
        // Keep the scroll viewport stable and Save reachable on compact displays.
        #if compiler(>=6.4)
            if #available(iOS 27, *) {
                toolbarMinimizationBehavior(.never, for: .navigationBar)
            } else {
                self
            }
        #else
            self
        #endif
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
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("How does this moment feel?")).font(.title2.bold())
                        Text(L("Skip any question. Come back as often as you like."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    moodCard
                    Rating(title: L("Urge intensity"), level: $urge)
                        .panel()
                    VStack(alignment: .leading, spacing: 12) {
                        Choices(
                            options: [
                                "Sad", "Afraid", "Calm", "Hopeful", "Proud", "Grateful", "Frustrated", "Relieved",
                            ], selected: $emotions)
                    }
                    .panel()
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("What’s influencing you?")).font(.headline)
                        Choices(options: HALTFlag.allCases.map(\.rawValue), selected: $flags)
                        Divider().padding(.vertical, 2)
                        roundedField(L("Other influences or triggers"), text: $influence, lines: 1...4)
                    }
                    .panel()
                    roundedField(L("A small win or a note"), text: $note, lines: 3...8)
                        .panel()
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .paperNavBar()
            .navigationTitle(L("Check in"))
            .navigationBarTitleDisplayMode(.inline)
            .fixedCheckInToolbar()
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
                    }
                    .accessibilityIdentifier("saveCheck")
                    .disabled(
                        mood == nil && emotions.isEmpty && flags.isEmpty && urge == nil
                            && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            && influence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var moodCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ForEach(MoodRating.allCases) { m in
                    let isSelected = mood == m
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            mood = isSelected ? nil : m
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(m.color.opacity(isSelected ? 1 : 0.26))
                                .frame(width: 48, height: 48)
                            Image(systemName: isSelected ? "checkmark" : m.icon)
                                .font(.body.weight(isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? .black : .black.opacity(0.68))
                        }
                        .overlay {
                            if isSelected {
                                Circle()
                                    .strokeBorder(Color.fern, lineWidth: 2.5)
                                    .frame(width: 56, height: 56)
                            }
                        }
                        .scaleEffect(isSelected ? 1.05 : 1)
                        .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L(m.label))
                    .accessibilityIdentifier("mood-\(m.rawValue)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            ZStack {
                HStack {
                    Text(L("Unpleasant")).foregroundStyle(.secondary)
                    Spacer()
                    Text(L("Pleasant")).foregroundStyle(.secondary)
                }
                if let mood {
                    Text(L(mood.label))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.fern)
                        .transition(.opacity)
                }
            }
            .font(.caption)
        }
        .panel()
    }

    private func roundedField(_ placeholder: String, text: Binding<String>, lines: ClosedRange<Int>) -> some View {
        TextField(placeholder, text: text, axis: .vertical)
            .lineLimit(lines)
            .roundedInput()
    }
}

struct History: View {
    private struct Input: Equatable {
        let revision: UUID
        let calendar: Calendar
    }

    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar
    @State private var date = Date()
    @State private var snapshot: (input: Input, stats: Insights)?
    @State private var opened = false

    var body: some View {
        let input = Input(revision: journal.data.revision, calendar: calendar)
        Group {
            if let snapshot, snapshot.input == input {
                history(snapshot.stats)
            } else {
                ProgressView()
            }
        }
        .navigationTitle(L("Insights"))
        .task(id: input) {
            guard snapshot?.input != input else { return }
            let entries = journal.data.checkIns
            let stats = await Task.detached(priority: .userInitiated) {
                Insights(entries: entries, calendar: input.calendar)
            }.value
            guard !Task.isCancelled else { return }
            snapshot = (input, stats)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(500))
            opened = true
        }
    }

    private func history(_ stats: Insights) -> some View {
        let day = stats.entries(on: date)
        return List {
            Section(L("Mood over time")) {
                if stats.hasMood {
                    Chart(stats.entries.prefix(60)) { item in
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
                if opened {
                    DatePicker(L("Date"), selection: $date, in: ...max(Date(), date), displayedComponents: .date)
                        .datePickerStyle(.graphical)
                } else {
                    // Building the calendar takes several frames. Hold its place until the screen has slid in.
                    Color.clear.frame(height: 340).accessibilityHidden(true)
                }
                LabeledContent(L("Entries"), value: day.count.formatted()).accessibilityIdentifier("entries")
                ForEach(day) { e in
                    let tags = ((e.emotions ?? []) + e.haltFlags.map(\.rawValue)).map(L).joined(separator: ", ")
                    VStack(alignment: .leading, spacing: 6) {
                        // A plain string avoids the slow first use of Text's own date formatting mid-scroll.
                        Text(e.date.formatted(date: .omitted, time: .shortened)).font(.headline)
                        if let m = e.mood { Text(L(m.label)) }
                        if let level = e.urgeLevel { Text(L("Urge intensity") + " · " + level.formatted()) }
                        if !tags.isEmpty { Text(tags) }
                        if let influence = e.influence, !influence.isEmpty { Text(influence) }
                        if !e.gratitudeNote.isEmpty { Text(e.gratitudeNote) }
                    }
                }
            }
        }
        .paperList()
    }
}
