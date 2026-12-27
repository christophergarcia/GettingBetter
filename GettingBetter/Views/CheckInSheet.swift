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
    private enum ChartRange: Int, CaseIterable, Identifiable {
        case recent = 14
        case month = 30
        case extended = 60

        var id: Int { rawValue }
        var label: String {
            switch self {
            case .recent: "Last 14"
            case .month: "Last 30"
            case .extended: "Last 60"
            }
        }
    }

    @Environment(\.appClock) private var clock
    private struct Input: Equatable {
        let revision: UUID
        let calendar: Calendar
        let day: Date
    }

    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var date = Date()
    @State private var snapshot: (input: Input, stats: Insights)?
    @State private var range: ChartRange = .recent
    @State private var showCalendar = false
    @State private var checkingIn = false

    private var quiet: Bool { reduceMotion || journal.data.quiet }

    var body: some View {
        let input = Input(
            revision: journal.data.revision,
            calendar: calendar,
            day: calendar.startOfDay(for: Date()))
        Group {
            if let snapshot, snapshot.input == input {
                if snapshot.stats.entries.isEmpty {
                    emptyState
                } else {
                    history(snapshot.stats)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.paper.ignoresSafeArea())
            }
        }
        .navigationTitle(L("Insights"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    checkingIn = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel(L("Check in"))
            }
        }
        .sheet(isPresented: $checkingIn) { CheckInSheet() }
        .task(id: input) {
            guard snapshot?.input != input else { return }
            let entries = journal.data.checkIns
            let now = Date()
            let stats = await Task.detached(priority: .userInitiated) {
                Insights(entries: entries, now: now, calendar: input.calendar)
            }.value
            guard !Task.isCancelled else { return }
            snapshot = (input, stats)
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "sun.and.horizon.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.fern)
                    .padding(20)
                    .background(Color.fern.opacity(0.11), in: .circle)
                    .accessibilityHidden(true)
                Text(L("Your insights will grow here"))
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                Text(L("Check in whenever you like to notice patterns in your mood and look back on past days."))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(L("Check in")) {
                    checkingIn = true
                }
                .gardenProminentButton()
                .controlSize(.large)
                .padding(.top, 4)
            }
            .padding(28)
            .frame(maxWidth: .infinity)
            .cardBackground()
            .padding(.horizontal, 20)
            .padding(.top, 24)
        }
        .paperNavBar()
    }

    private func history(_ stats: Insights) -> some View {
        let day = stats.entries(on: date)
        let isToday = calendar.isDateInToday(date)
        return List {
            if stats.hasMood {
                Section {
                    overviewCard(stats)
                } header: {
                    Text(L("At a glance")).font(.headline).foregroundStyle(Color.primary)
                }

                Section {
                    moodChartCard(stats)
                } header: {
                    Text(L("Mood over time")).font(.headline).foregroundStyle(Color.primary)
                }
            }

            if let flag = stats.association {
                Section {
                    noticingCard(flag)
                } header: {
                    Text(L("Something to notice")).font(.headline).foregroundStyle(Color.primary)
                }
            }

            Section {
                dayNavigator(isToday: isToday)
                if showCalendar {
                    DatePicker(L("Date"), selection: $date, in: ...max(Date(), date), displayedComponents: .date)
                        .datePickerStyle(.graphical)
                }
                LabeledContent(L("Entries"), value: day.count.formatted())
                    .accessibilityIdentifier("entries")
                if day.isEmpty {
                    emptyDayRow(stats: stats)
                } else {
                    ForEach(day) { entry in
                        entryRow(entry)
                    }
                }
            } header: {
                Text(L("Check-in history")).font(.headline).foregroundStyle(Color.primary)
            }
        }
        .paperList()
    }

    private func overviewCard(_ stats: Insights) -> some View {
        let headerLayout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        let metricsLayout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 14) {
            if let mood = stats.recentMood {
                headerLayout {
                    moodBadge(mood, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("Recent mood"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(trendHeadline(for: stats, fallback: mood))
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let c = stats.comparison {
                metricsLayout {
                    metricPill(
                        title: L("Last 7 days"),
                        subtitle: c.recentInterval.formatted(.interval.day().month()),
                        score: c.recent,
                        emphasize: true)
                    metricPill(
                        title: L("Previous 7 days"),
                        subtitle: c.previousInterval.formatted(.interval.day().month()),
                        score: c.previous,
                        emphasize: false)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(L("Check in with a mood during both the last 7 days and the previous 7 days to compare."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    private func trendHeadline(for stats: Insights, fallback: MoodRating) -> String {
        switch stats.trend {
        case .brighter: L("Feeling a bit brighter lately")
        case .steady: L("Holding steady lately")
        case .heavier: L("A little heavier lately")
        case nil: L(fallback.label)
        }
    }

    private func metricPill(title: String, subtitle: String, score: Double, emphasize: Bool) -> some View {
        let formatted = score.formatted(.number.precision(.fractionLength(0...1)))
        return VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(formatted) / 5")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(emphasize ? Color.fern : .primary)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: type.isAccessibilitySize ? nil : .infinity, alignment: .topLeading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.fern.opacity(emphasize ? 0.1 : 0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func moodChartCard(_ stats: Insights) -> some View {
        let points = Array(stats.recentMoods.prefix(range.rawValue).reversed())
        return VStack(alignment: .leading, spacing: 12) {
            if stats.recentMoods.count > ChartRange.recent.rawValue {
                Picker(L("Range"), selection: $range) {
                    ForEach(ChartRange.allCases) { option in
                        Text(L(option.label)).tag(option)
                    }
                }
                .pickerStyle(.segmented)
            }
            Chart(points) { item in
                if let mood = item.mood {
                    if points.count >= 2 {
                        AreaMark(x: .value(L("Date"), item.date), yStart: .value(L("Mood"), 1), yEnd: .value(L("Mood"), mood.rawValue))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.fern.opacity(0.16), Color.fern.opacity(0.0)],
                                    startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value(L("Date"), item.date), y: .value(L("Mood"), mood.rawValue))
                            .foregroundStyle(Color.fern.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    PointMark(x: .value(L("Date"), item.date), y: .value(L("Mood"), mood.rawValue))
                        .foregroundStyle(Color.fern)
                        .symbolSize(points.count > 30 ? 28 : 44)
                        .accessibilityLabel(L(mood.label))
                }
            }
            .chartYScale(domain: 0.7...5.3)
            .chartYAxis {
                AxisMarks(position: .leading, values: [1, 3, 5]) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(.secondary.opacity(0.25))
                    AxisValueLabel {
                        if let level = value.as(Int.self), let rating = MoodRating(rawValue: level) {
                            Text(L(rating.label))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 180)
            Text(L("Recent mood check-ins from Rough to Bright."))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func noticingCard(_ flag: HALTFlag) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: flag.icon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.berry)
                    .frame(width: 38, height: 38)
                    .background(Color.berry.opacity(0.12), in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L(flag.rawValue))
                        .font(.headline)
                    Text(L("Urges were often higher when you noted this."))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(
                L(
                    flag == .lonely
                        ? "Consider a check-in with someone you trust."
                        : "Would a pause to check your needs help?"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.fern)
                .fixedSize(horizontal: false, vertical: true)
            Text(L("This is an association in your entries. Many things could play a part."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }

    private func dayNavigator(isToday: Bool) -> some View {
        let label = formattedDay(date)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Button {
                    stepDay(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(L("Previous day"))

                Button {
                    if quiet {
                        showCalendar.toggle()
                    } else {
                        withAnimation(.snappy(duration: 0.25)) { showCalendar.toggle() }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .foregroundStyle(Color.fern)
                        Text(label)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Image(systemName: showCalendar ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(L("Choose a date"))
                .accessibilityValue(label)

                Button {
                    stepDay(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .disabled(isToday || date > Date())
                .accessibilityLabel(L("Next day"))
            }
            if !isToday {
                HStack {
                    Spacer()
                    Button(L("Today")) {
                        date = Date()
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Spacer()
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func emptyDayRow(stats: Insights) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("No check-ins on this day."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let latest = stats.latestEntryDate, !calendar.isDate(latest, inSameDayAs: date) {
                Button(L("Jump to latest check-in")) {
                    if quiet {
                        date = latest
                    } else {
                        withAnimation(.snappy(duration: 0.25)) { date = latest }
                    }
                }
                .font(.subheadline.weight(.medium))
            }
        }
        .padding(.vertical, 4)
    }

    private func entryRow(_ entry: DailyCheckIn) -> some View {
        let tags = ((entry.emotions ?? []) + entry.haltFlags.map(\.rawValue)).map(L)
        let headerLayout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 10) {
            headerLayout {
                if let mood = entry.mood {
                    moodBadge(mood, size: 36)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(Color.fern)
                        .frame(width: 36, height: 36)
                        .background(Color.fern.opacity(0.11), in: .circle)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.mood.map { L($0.label) } ?? L("Check-in"))
                        .font(.headline)
                    // A plain string avoids the slow first use of Text's own date formatting mid-scroll.
                    Text(entry.date.formatted(clock.time))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if !type.isAccessibilitySize { Spacer(minLength: 4) }
                if let level = entry.urgeLevel {
                    Label(L("Urge intensity") + " · " + level.formatted(), systemImage: "water.waves")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.fern)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.fern.opacity(0.1), in: .capsule)
                }
            }

            if !tags.isEmpty {
                ChipFlow(spacing: 6) {
                    ForEach(tags, id: \.self) { tag in
                        Text(tag)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary.opacity(0.84))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.fern.opacity(0.085), in: .capsule)
                    }
                }
            }

            if let influence = entry.influence, !influence.isEmpty {
                Label(influence, systemImage: "sparkles")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !entry.gratitudeNote.isEmpty {
                Text(entry.gratitudeNote)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.fern.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(.vertical, 4)
    }

    private func moodBadge(_ rating: MoodRating, size: CGFloat) -> some View {
        Image(systemName: rating.icon)
            .font(size > 40 ? .title3.weight(.medium) : .body.weight(.medium))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(Color.primary.opacity(0.84))
            .frame(width: size, height: size)
            .background(rating.color.opacity(0.27), in: .circle)
            .accessibilityHidden(true)
    }

    private func formattedDay(_ target: Date) -> String {
        if calendar.isDateInToday(target) { return L("Today") }
        if calendar.isDateInYesterday(target) { return L("Yesterday") }
        return target.formatted(date: .abbreviated, time: .omitted)
    }

    private func stepDay(by delta: Int) {
        guard let next = calendar.date(byAdding: .day, value: delta, to: date) else { return }
        let now = Date()
        date = min(next, now)
    }
}
