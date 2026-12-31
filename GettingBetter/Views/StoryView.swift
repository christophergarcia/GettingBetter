import SwiftUI

struct StoryView: View {
    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var selectedGoalID: UUID?
    @State private var selectedKind: StoryEntry.Kind?
    @State private var groups: [StoryTimeline.MonthGroup] = []
    @State private var allEntries: [StoryEntry] = []
    @State private var onThisDay: [OnThisDay.Item] = []
    @State private var hideOnThisDay = false
    @State private var loadedKey: LoadKey?
    @State private var search = ""
    @State private var showingFilm = false
    @State private var addingMemory = false
    @State private var selectedCapsule: TimeCapsule?
    @State private var selectedKeepsake: Keepsake?

    private struct LoadKey: Equatable {
        let revision: UUID
        let space: HomeSpace
        let goalID: UUID?
        let kind: StoryEntry.Kind?
        let search: String
        let day: Date
    }

    private var readyCapsulesCount: Int {
        let now = Date()
        return (journal.data.timeCapsules ?? []).filter { $0.openedAt == nil && $0.unlockDate <= now }.count
    }

    private var sealedCapsulesCount: Int {
        let now = Date()
        return (journal.data.timeCapsules ?? []).filter { !$0.isUnlocked(at: now) }.count
    }

    var body: some View {
        let now = Date()
        let key = LoadKey(
            revision: journal.data.revision,
            space: journal.space,
            goalID: selectedGoalID,
            kind: selectedKind,
            search: search,
            day: calendar.startOfDay(for: now))
        List {
            if search.isEmpty {
                if !hideOnThisDay, !onThisDay.isEmpty, !journal.data.discreet {
                    Section {
                        onThisDayCard
                    } header: {
                        HStack {
                            Text(L("On this day")).font(.headline).foregroundStyle(Color.primary)
                            Spacer()
                            Button {
                                hideOnThisDay = true
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption.weight(.semibold))
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .accessibilityLabel(L("Hide On this day"))
                        }
                    }
                }

                Section {
                    if journal.active != nil && !journal.data.discreet {
                        Button { showingFilm = true } label: {
                            HStack {
                                Image(systemName: "play.rectangle.fill").accessibilityHidden(true)
                                Text(L("Journey film")).fixedSize(horizontal: false, vertical: true)
                            }
                                .font(.headline).frame(minHeight: 48)
                        }.fullScreenCover(isPresented: $showingFilm) {
                            if let goal = journal.data.goals.first(where: { $0.id == selectedGoalID }) ?? journal.active {
                                JourneyFilm(journal: journal, goal: goal)
                            }
                        }
                    }
                    NavigationLink {
                        TimeCapsulesView()
                    } label: {
                        hubRow(
                            title: "Time capsules",
                            subtitle: capsuleSubtitle,
                            symbol: readyCapsulesCount > 0 ? "envelope.badge.fill" : "envelope.fill",
                            accent: readyCapsulesCount > 0 ? Color.berry : Color.fern)
                    }
                    .accessibilityIdentifier("storyCapsules")

                    NavigationLink {
                        YearInReviewView()
                    } label: {
                        hubRow(
                            title: "Year in review",
                            subtitle: L("A private, illustrated look back"),
                            symbol: "sparkles.rectangle.stack.fill",
                            accent: Color.fern)
                    }
                    .accessibilityIdentifier("storyYearInReview")

                    NavigationLink {
                        JourneyBookView(initialEntries: allEntries)
                    } label: {
                        hubRow(
                            title: "Journey book",
                            subtitle: L("Export selected entries as a printable PDF"),
                            symbol: "book.closed.fill",
                            accent: Color.fern)
                    }
                    .accessibilityIdentifier("storyJourneyBook")
                } header: {
                    Text(L("Highlights")).font(.headline).foregroundStyle(Color.primary)
                }
            }

            Section {
                if journal.data.goals.count > 1 {
                    Picker(L("Journey"), selection: $selectedGoalID) {
                        Text(L("All journeys")).tag(UUID?.none)
                        ForEach(journal.data.goals) { goal in
                            Text(goal.title).tag(Optional(goal.id))
                        }
                    }
                }
                filterChips
            } header: {
                Text(L("Timeline")).font(.headline).foregroundStyle(Color.primary)
            }

            if groups.isEmpty, !search.isEmpty {
                ContentUnavailableView.search(text: search)
            } else if groups.isEmpty, loadedKey != nil {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L("Your story grows here"))
                            .font(.headline)
                        Text(L("Memories, photo keepsakes, milestones, personal victories and reflections appear here in order."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            } else {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.entries) { entry in
                            storyRow(entry)
                        }
                    } header: {
                        Text(group.date.formatted(.dateTime.month(.wide).year()))
                            .font(.headline)
                            .foregroundStyle(Color.primary)
                    }
                }
            }
        }
        .searchable(text: $search)
        .navigationTitle(L("Your story"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .paperList()
        .toolbar {
            if !journal.data.goals.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        addingMemory = true
                    } label: {
                        Label(L("Add a memory"), systemImage: "plus")
                    }
                    .accessibilityIdentifier("storyAddMemory")
                }
            }
        }
        .sheet(isPresented: $addingMemory) {
            if let goal = journal.data.goals.first(where: { $0.id == selectedGoalID }) ?? journal.active ?? journal.data.goals.first {
                AddStoryMemorySheet(goal: goal)
            }
        }
        .sheet(item: $selectedCapsule) { capsule in
            NavigationStack {
                TimeCapsuleRevealView(capsule: capsule)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(L("Close")) { selectedCapsule = nil }
                        }
                    }
            }
        }
        .sheet(item: $selectedKeepsake) { keepsake in
            KeepsakeEditor(item: keepsake)
        }
        .task(id: key) {
            guard key != loadedKey else { return }
            if !key.search.isEmpty {
                do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
            }
            let archive = journal.data
            let space = journal.space
            let cal = calendar
            let goalFilter = selectedGoalID
            let kindFilter = selectedKind
            let current = Date()
            let built = await Task.detached(priority: .userInitiated) {
                let timeline = StoryTimeline(
                    archive: archive, space: space, goalID: goalFilter, now: current, calendar: cal)
                let grouped = timeline.grouped(by: kindFilter, calendar: cal, search: key.search)
                let anniversaries = OnThisDay.items(in: archive, now: current, calendar: cal)
                return (timeline.entries, grouped, anniversaries)
            }.value
            guard !Task.isCancelled else { return }
            allEntries = built.0
            groups = built.1
            onThisDay = built.2
            loadedKey = key
        }
    }

    private var capsuleSubtitle: String {
        if readyCapsulesCount > 0 {
            return readyCapsulesCount.formatted() + " " + L("ready to open")
        }
        if sealedCapsulesCount > 0 {
            return sealedCapsulesCount.formatted() + " " + L("sealed for later")
        }
        return L("Letters, photos and voice notes for future dates")
    }

    private var onThisDayCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(onThisDay) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "sun.horizon.fill")
                            .foregroundStyle(Color.fern)
                            .accessibilityHidden(true)
                        Text(
                            item.yearsAgo == 1
                                ? L("1 year ago")
                                : "\(item.yearsAgo) " + L("years ago")
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.fern)
                        if let goalTitle = item.goalTitle {
                            Text("· " + goalTitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if item.title != L("Memory") {
                        Text(item.title).font(.headline)
                    }
                    if !item.body.isEmpty {
                        Text(item.body)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let photo = item.photo, let photoID = item.photoID {
                        KeepsakePhotoView(id: photoID, data: photo, label: item.title)
                            .frame(maxHeight: 220)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .accessibilityIdentifier("onThisDayCard")
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(title: L("All"), selected: selectedKind == nil) {
                    selectedKind = nil
                }
                ForEach(StoryEntry.Kind.allCases) { kind in
                    chip(title: L(kind.rawValue), selected: selectedKind == kind) {
                        selectedKind = selectedKind == kind ? nil : kind
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
    }

    private func chip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(minHeight: 44)
                .foregroundStyle(selected ? Color.paper : Color.fern)
                .background(selected ? Color.fern : Color.fern.opacity(0.1), in: .capsule)
                .overlay {
                    if selected || contrast == .increased {
                        Capsule().strokeBorder(selected ? Color.paper : Color.fern, lineWidth: 1)
                            .padding(selected ? 3 : 0)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func hubRow(title: String, subtitle: String, symbol: String, accent: Color) -> some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(accent)
                .frame(minWidth: 44, minHeight: 44)
                .background(accent.opacity(0.11), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L(title)).font(.headline).foregroundStyle(Color.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }

    @ViewBuilder
    private func storyRow(_ entry: StoryEntry) -> some View {
        let content = VStack(alignment: .leading, spacing: 8) {
            let kind = Label(L(entry.kind.singularLabel), systemImage: entry.kind.icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(entry.kind == .milestone ? Color.berry : Color.fern)
            let date = Text(entry.date.formatted(date: .abbreviated, time: .omitted))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    kind
                    if let sub = entry.subtitle, !sub.isEmpty { Text("· " + sub) }
                    Spacer(minLength: 4)
                    date
                }
                VStack(alignment: .leading, spacing: 4) {
                    kind
                    if let sub = entry.subtitle, !sub.isEmpty { Text(sub) }
                    date
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(.caption)
            .foregroundStyle(Color.primary.opacity(contrast == .increased ? 1 : 0.75))
            .accessibilityElement(children: .combine)
            if entry.title != L(entry.kind.singularLabel) {
                Text(entry.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !entry.body.isEmpty {
                Text(entry.body)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let voice = entry.voiceNote {
                MemoryPlayback(data: voice)
            }
            if let photo = entry.photo, let photoID = entry.photoID {
                KeepsakePhotoView(id: photoID, data: photo, label: entry.title)
                    .frame(maxHeight: 240)
            }
        }
        .padding(.vertical, 4)

        if entry.kind == .capsule,
            let sourceID = entry.sourceID,
            let capsule = (journal.data.timeCapsules ?? []).first(where: { $0.id == sourceID })
        {
            Button {
                selectedCapsule = capsule
            } label: {
                content
            }
            .buttonStyle(.plain)
        } else if entry.kind == .photo,
            let sourceID = entry.sourceID,
            let keepsake = journal.data.keepsakes.first(where: { $0.id == sourceID })
        {
            Button {
                selectedKeepsake = keepsake
            } label: {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }
}

struct AddStoryMemorySheet: View {
    let goal: RecoveryGoal
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var chosenGoalID: UUID
    @State private var text = ""
    @State private var date = Date()
    @State private var revisitOnThisDay = false
    @State private var voice = VoiceNoteController()

    init(goal: RecoveryGoal) {
        self.goal = goal
        _chosenGoalID = State(initialValue: goal.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                if journal.data.goals.count > 1 {
                    Picker(L("Journey"), selection: $chosenGoalID) {
                        ForEach(journal.data.goals) { item in
                            Text(item.title).tag(item.id)
                        }
                    }
                }
                TextField(L("An action, victory or memory"), text: $text, axis: .vertical)
                    .accessibilityIdentifier("memoryText")
                MemoryRecording(audio: voice, text: $text)
                DatePicker(L("Date"), selection: $date, in: ...Date(), displayedComponents: .date)
                Toggle(L("Include in On this day"), isOn: $revisitOnThisDay)
                    .accessibilityIdentifier("revisitOnThisDayToggle")
            }
            .paperList()
            .onDisappear { voice.cleanup() }
            .navigationTitle(L("Add a memory"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save")) {
                        _ = journal.remember(text, on: date, for: chosenGoalID, revisitOnThisDay: revisitOnThisDay, voiceNote: voice.clip)
                        dismiss()
                    }
                    .accessibilityIdentifier("saveMemory")
                    .disabled(voice.recording || voice.transcribing ||
                        (text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && voice.clip == nil))
                }
            }
        }
    }
}
