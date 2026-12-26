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
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @ScaledMetric(relativeTo: .subheadline) private var markWidth: CGFloat = 18

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(ChipFlow())
        layout {
            ForEach(options, id: \.self) { name in
                let active = selected.contains(name)
                Button {
                    if active { selected.removeAll { $0 == name } } else { selected.append(name) }
                } label: {
                    // Keep each choice in place as a checkmark appears or disappears.
                    Text(L(name))
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, active ? markWidth : markWidth / 2)
                        .padding(.trailing, active ? 0 : markWidth / 2)
                        .overlay(alignment: .leading) {
                            if active {
                                Image(systemName: "checkmark").font(.caption.bold())
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .frame(maxWidth: type.isAccessibilitySize ? .infinity : nil, minHeight: 44)
                        .foregroundStyle(active ? (scheme == .dark ? Color.black : Color.white) : .primary)
                        .background(active ? Color.fern : Color.fern.opacity(0.085), in: .rect(cornerRadius: 22))
                        .overlay {
                            if contrast == .increased {
                                RoundedRectangle(cornerRadius: 22).strokeBorder(Color.fern)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L(name))
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Rating: View {
    var title: String
    @Binding var level: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    heading
                    Spacer(minLength: 8)
                    status
                }
                VStack(alignment: .leading, spacing: 4) {
                    heading
                    status
                }
            }
            Slider(
                value: Binding(
                    get: { Double(level ?? 5) },
                    set: { level = Int($0.rounded()) }),
                in: 0...10,
                step: 1
            ) {
                Text(title)
            } minimumValueLabel: {
                Text(0.formatted())
            } maximumValueLabel: {
                Text(10.formatted())
            } onEditingChanged: { editing in
                if editing && level == nil { level = 5 }
            }
            .font(.footnote.monospacedDigit())
            .tint(level == nil ? Color.secondary.opacity(0.35) : Color.fern)
            .frame(minHeight: 44)
            .accessibilityValue(level.map { $0.formatted() } ?? L("Rate from 0 to 10"))
        }
    }

    private var heading: some View {
        Text(title).font(.headline).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var status: some View {
        if let level {
            HStack(spacing: 12) {
                Text(level.formatted())
                    .font(.title3.bold().monospacedDigit())
                    .foregroundStyle(Color.fern)
                    .accessibilityHidden(true)
                Button { self.level = nil } label: {
                    Text(L("Clear")).font(.subheadline.weight(.medium))
                        .frame(minWidth: 44, minHeight: 44).contentShape(.rect)
                }
            }
        } else {
            Text(L("Rate from 0 to 10"))
                .font(.footnote)
                .foregroundStyle(Color.primary.opacity(0.72))
                .frame(minHeight: 44)
        }
    }
}

struct CheckInSheet: View {
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @State private var mood: MoodRating?
    @State private var emotions: [String] = []
    @State private var flags: [String] = []
    @State private var urge: Int?
    @State private var note = ""
    @State private var influence = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("How does this moment feel?"))
                            .font(.title2.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text(L("Skip any question. Come back as often as you like."))
                            .font(.subheadline)
                            .foregroundStyle(Color.primary.opacity(0.72))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 14) {
                        if type.isAccessibilitySize {
                            moodRows
                        } else {
                            ViewThatFits(in: .horizontal) {
                                HStack(alignment: .top, spacing: 4) {
                                    ForEach(MoodRating.allCases) { moodButton($0, inline: true) }
                                }
                                moodRows
                            }
                        }
                        Divider()
                        Text(L("Emotions")).font(.headline).accessibilityAddTraits(.isHeader)
                        Choices(
                            options: [
                                "Sad", "Afraid", "Calm", "Hopeful", "Proud", "Grateful", "Frustrated", "Relieved",
                            ], selected: $emotions)
                    }
                    .panel()
                    Rating(title: L("Urge intensity"), level: $urge)
                        .panel()
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("What’s influencing you?")).font(.headline).accessibilityAddTraits(.isHeader)
                        Choices(options: HALTFlag.allCases.map(\.rawValue), selected: $flags)
                        roundedField(L("Other influences or triggers"), text: $influence, lines: 1...4)
                    }
                    .panel()
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("Private note")).font(.headline).accessibilityAddTraits(.isHeader)
                        roundedField(L("A small win or a note"), text: $note, lines: 3...8)
                    }
                    .panel()
                }
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .paperNavBar()
            .navigationTitle(L("Check in"))
            .navigationBarTitleDisplayMode(.inline)
            .fixedNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Cancel"), systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save"), systemImage: "checkmark") {
                        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedInfluence = influence.trimmingCharacters(in: .whitespacesAndNewlines)
                        journal.data.checkIns.insert(
                            DailyCheckIn(
                                id: UUID(), date: Date(), mood: mood,
                                urgeLevel: urge, haltFlags: flags.compactMap(HALTFlag.init(rawValue:)),
                                gratitudeNote: trimmedNote, emotions: emotions, influence: trimmedInfluence), at: 0)
                        dismiss()
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("saveCheck")
                    .disabled(
                        mood == nil && emotions.isEmpty && flags.isEmpty && urge == nil
                            && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            && influence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var moodRows: some View {
        VStack(spacing: 10) {
            ForEach(MoodRating.allCases) { moodButton($0, inline: false) }
        }
    }

    private func moodButton(_ rating: MoodRating, inline: Bool) -> some View {
        let selected = mood == rating
        let layout = inline ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 16))
        return Button {
            mood = selected ? nil : rating
        } label: {
            layout {
                Image(systemName: rating.icon)
                    .font(.title3.weight(.medium))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(Color.primary.opacity(0.84))
                    .frame(width: 48, height: 48)
                    .background(rating.color.opacity(0.27), in: .circle)
                    .overlay {
                        if selected { Circle().strokeBorder(Color.fern, lineWidth: 2) }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.body.bold())
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                .foregroundStyle(Color.fern)
                                .padding(1)
                                .background(Color.cardSurface, in: .circle)
                                .offset(x: 3, y: 3)
                        }
                    }
                Text(L(rating.label))
                    .font(inline ? .footnote.weight(.semibold) : .body.weight(.medium))
                    .foregroundStyle(selected ? Color.fern : .primary)
                    .fixedSize(horizontal: inline, vertical: true)
                if !inline { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L(rating.label))
        .accessibilityIdentifier("mood-\(rating.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func roundedField(_ placeholder: String, text: Binding<String>, lines: ClosedRange<Int>) -> some View {
        TextField(placeholder, text: text, axis: .vertical)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
            .roundedInput()
    }
}

struct History: View {
    @Environment(\.appClock) private var clock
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
                        Text(e.date.formatted(clock.time)).font(.headline)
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
