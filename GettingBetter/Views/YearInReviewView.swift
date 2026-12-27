import SwiftUI
import UniformTypeIdentifiers

struct YearInReviewView: View {
    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduced

    @State private var selectedYear: Int = Calendar.current.component(.year, from: Date())
    @State private var years: [Int] = []
    @State private var review: YearInReview?
    @State private var page = 0
    @State private var showBook = false
    @State private var bookEntries: [StoryEntry] = []

    private var cardCount: Int {
        guard let review, !review.isEmpty else { return 1 }
        return 5
    }

    var body: some View {
        VStack(spacing: 12) {
            if years.count > 1 {
                Picker(L("Year"), selection: $selectedYear) {
                    ForEach(years, id: \.self) { year in
                        Text(String(year)).tag(year)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18)
                .padding(.top, 8)
            }

            if let review {
                if review.isEmpty {
                    emptyView(year: review.year)
                } else {
                    TabView(selection: $page) {
                        coverCard(review).tag(0)
                        feelingsCard(review).tag(1)
                        practicesCard(review).tag(2)
                        highlightsCard(review).tag(3)
                        closingCard(review).tag(4)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(reduced || journal.data.quiet ? nil : .easeInOut(duration: 0.25), value: page)

                    pageControls
                        .padding(.horizontal, 18)
                        .padding(.bottom, 12)
                }
            } else {
                Spacer()
                ProgressView()
                Spacer()
            }
        }
        .paperNavBar()
        .navigationTitle(L("Year in review"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showBook) {
            JourneyBookSheet(
                initialEntries: bookEntries,
                initialTitle: "\(L("Year in review")) \(selectedYear)",
                initialYear: selectedYear)
        }
        .task(id: "\(journal.data.revision)-\(selectedYear)-\(journal.space.rawValue)") {
            let archive = journal.data
            let space = journal.space
            let cal = calendar
            let currentYear = selectedYear
            let now = Date()
            let result = await Task.detached(priority: .userInitiated) {
                let avail = YearInReview.availableYears(in: archive, now: now, calendar: cal)
                let chosen = avail.contains(currentYear) ? currentYear : (avail.first ?? currentYear)
                let summary = YearInReview(archive: archive, year: chosen, space: space, now: now, calendar: cal)
                let timeline = StoryTimeline(archive: archive, space: space, now: now, calendar: cal)
                return (avail, chosen, summary, timeline.entries)
            }.value
            guard !Task.isCancelled else { return }
            years = result.0
            if selectedYear != result.1 { selectedYear = result.1 }
            review = result.2
            bookEntries = result.3
            page = 0
        }
    }

    private var pageControls: some View {
        HStack {
            Button {
                if page > 0 { page -= 1 }
            } label: {
                Label(L("Previous"), systemImage: "chevron.left")
                    .frame(minHeight: 44)
            }
            .disabled(page == 0)

            Spacer()
            Text("\(page + 1) / \(cardCount)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityLabel(L("Card") + " \(page + 1) / \(cardCount)")
            Spacer()

            Button {
                if page + 1 < cardCount { page += 1 }
            } label: {
                Label(L("Next"), systemImage: "chevron.right")
                    .labelStyle(.titleAndIcon)
                    .frame(minHeight: 44)
            }
            .disabled(page + 1 >= cardCount)
        }
    }

    private func emptyView(year: Int) -> some View {
        VStack(spacing: 14) {
            SpaceArt(space: journal.space)
                .frame(height: 170)
                .clipShape(.rect(cornerRadius: 20))
                .accessibilityHidden(true)
            Text(L("Nothing recorded yet for") + " \(year)")
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text(L("Check-ins, practices, memories and milestones from this year will appear here privately."))
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .panel()
        .padding(18)
        .frame(maxHeight: .infinity)
    }

    private func cardShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                content()
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(22)
            .panel()
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
    }

    private func coverCard(_ r: YearInReview) -> some View {
        cardShell {
            SpaceArt(space: journal.space)
                .frame(height: 180)
                .clipShape(.rect(cornerRadius: 18))
                .drawingGroup()
                .accessibilityHidden(true)
            Text(String(r.year))
                .font(.largeTitle.bold())
                .foregroundStyle(Color.fern)
            Text(L("Your year in review"))
                .font(.title2.bold())
            Text(L("A private reflection on the moments you showed up for yourself."))
                .font(.body)
                .foregroundStyle(.secondary)
            Divider()
            HStack(spacing: 16) {
                statBlock(value: r.checkInCount.formatted(), label: L("Check-ins"))
                statBlock(value: r.practiceCount.formatted(), label: L("Practices"))
                statBlock(value: r.memories.count.formatted(), label: L("Memories"))
            }
        }
    }

    private func feelingsCard(_ r: YearInReview) -> some View {
        cardShell {
            Label(L("How the year felt"), systemImage: "sun.max.fill")
                .font(.title3.bold())
                .foregroundStyle(Color.fern)
            if r.moodCounts.isEmpty {
                Text(L("No mood ratings recorded this year."))
                    .foregroundStyle(.secondary)
            } else {
                let total = max(1, r.moodCounts.reduce(0) { $0 + $1.count })
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(r.moodCounts) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(L(item.label)).font(.subheadline.weight(.medium))
                                Spacer()
                                Text(item.count.formatted()).font(.subheadline).foregroundStyle(.secondary)
                            }
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(Color.fern.opacity(0.14))
                                    .overlay(alignment: .leading) {
                                        Capsule()
                                            .fill(Color.fern)
                                            .frame(width: max(8, proxy.size.width * CGFloat(item.count) / CGFloat(total)))
                                    }
                            }
                            .frame(height: 8)
                            .accessibilityHidden(true)
                        }
                    }
                }
            }
            if !r.topEmotions.isEmpty {
                Divider()
                Text(L("Most noticed emotions")).font(.headline)
                ForEach(r.topEmotions) { item in
                    LabeledContent(L(item.label), value: item.count.formatted())
                }
            }
        }
    }

    private func practicesCard(_ r: YearInReview) -> some View {
        cardShell {
            Label(L("What helped"), systemImage: "wind")
                .font(.title3.bold())
                .foregroundStyle(Color.fern)
            if r.practiceCount == 0 {
                Text(L("No practices recorded this year."))
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 16) {
                    statBlock(value: r.practiceCount.formatted(), label: L("Sessions"))
                    statBlock(value: r.practiceMinutes.formatted(), label: L("Minutes"))
                }
                if !r.helpfulPractices.isEmpty {
                    Divider()
                    Text(L("Marked helpful most often")).font(.headline)
                    ForEach(r.helpfulPractices) { item in
                        LabeledContent(L(item.label), value: item.count.formatted())
                    }
                }
            }
        }
    }

    private func highlightsCard(_ r: YearInReview) -> some View {
        cardShell {
            Label(L("Milestones and memories"), systemImage: "sparkles")
                .font(.title3.bold())
                .foregroundStyle(Color.fern)
            if !r.milestones.isEmpty {
                Text(L("Milestones")).font(.headline)
                ForEach(r.milestones.prefix(5)) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.semibold))
                        Text(item.body + " · " + item.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !r.memories.isEmpty {
                if !r.milestones.isEmpty { Divider() }
                Text(L("Saved memories")).font(.headline)
                ForEach(r.memories.prefix(4)) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.body)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(item.title + " · " + item.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !r.photos.isEmpty {
                Divider()
                ForEach(r.photos.prefix(2)) { keepsake in
                    if let photo = keepsake.photo {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(keepsake.name).font(.headline)
                            KeepsakePhotoView(id: keepsake.id, data: photo, label: keepsake.name)
                                .frame(maxHeight: 200)
                        }
                    }
                }
            }
            if r.milestones.isEmpty && r.memories.isEmpty && !r.victories.isEmpty {
                Text(L("Personal victories")).font(.headline)
                ForEach(r.victories.prefix(5)) { item in
                    Text(item.body).font(.body)
                }
            }
        }
    }

    private func closingCard(_ r: YearInReview) -> some View {
        cardShell {
            SpaceArt(space: journal.space)
                .frame(height: 150)
                .clipShape(.rect(cornerRadius: 16))
                .drawingGroup()
                .accessibilityHidden(true)
            Text(L("Every step counts."))
                .font(.title2.bold())
                .foregroundStyle(Color.fern)
            Text(L("Nothing in this summary is shared automatically. You can keep it here or export selected memories as a printable PDF journey book."))
                .font(.body)
                .foregroundStyle(.secondary)
            Button {
                showBook = true
            } label: {
                Label(L("Create journey book"), systemImage: "book.closed.fill")
                    .frame(maxWidth: .infinity)
            }
            .gardenProminentButton()
            .controlSize(.large)
            .padding(.top, 4)
        }
    }

    private func statBlock(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.bold()).foregroundStyle(Color.fern)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct JourneyBookSheet: View {
    let initialEntries: [StoryEntry]
    var initialTitle: String? = nil
    var initialYear: Int? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            JourneyBookView(
                initialEntries: initialEntries,
                initialTitle: initialTitle,
                initialYear: initialYear)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Cancel")) { dismiss() }
                }
            }
        }
    }
}

struct JourneyBookView: View {
    let initialEntries: [StoryEntry]
    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar

    @State private var title: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var includedKinds: Set<StoryEntry.Kind> = [.memory, .photo, .milestone, .victory]
    @State private var excludedIDs: Set<String> = []
    @State private var showPicker = false
    @State private var rendering = false
    @State private var pdfDocument: ExportFile?
    @State private var exporting = false
    @State private var errorMessage = ""

    init(initialEntries: [StoryEntry], initialTitle: String? = nil, initialYear: Int? = nil) {
        self.initialEntries = initialEntries
        _title = State(initialValue: initialTitle ?? L("My journey book"))
        let now = Date()
        if let year = initialYear {
            let cal = Calendar.current
            let start = cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? now
            let end = min(now, cal.date(from: DateComponents(year: year, month: 12, day: 31)) ?? now)
            _startDate = State(initialValue: start)
            _endDate = State(initialValue: end)
        } else {
            let earliest = initialEntries.map(\.date).min() ?? now
            _startDate = State(initialValue: earliest)
            _endDate = State(initialValue: now)
        }
    }

    private var matchingEntries: [StoryEntry] {
        let from = calendar.startOfDay(for: min(startDate, endDate))
        let toEnd = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: max(startDate, endDate)))
            ?? max(startDate, endDate)
        return initialEntries.filter { entry in
            includedKinds.contains(entry.kind) && entry.date >= from && entry.date < toEnd
        }
    }

    private var selectedEntries: [StoryEntry] {
        matchingEntries.filter { !excludedIDs.contains($0.id) }
    }

    var body: some View {
        Form {
                Section {
                    TextField(L("Book title"), text: $title)
                        .accessibilityIdentifier("bookTitle")
                    DatePicker(L("From"), selection: $startDate, in: ...Date(), displayedComponents: .date)
                    DatePicker(L("To"), selection: $endDate, in: ...Date(), displayedComponents: .date)
                } header: {
                    Text(L("Cover and dates")).font(.headline).foregroundStyle(Color.primary)
                }

                Section {
                    ForEach(StoryEntry.Kind.allCases) { kind in
                        Toggle(
                            L(kind.rawValue),
                            isOn: Binding(
                                get: { includedKinds.contains(kind) },
                                set: { on in
                                    if on { includedKinds.insert(kind) } else { includedKinds.remove(kind) }
                                }))
                    }
                } header: {
                    Text(L("Include")).font(.headline).foregroundStyle(Color.primary)
                }

                Section {
                    LabeledContent(L("Selected entries"), value: selectedEntries.count.formatted())
                    if !matchingEntries.isEmpty {
                        DisclosureGroup(L("Choose individual entries"), isExpanded: $showPicker) {
                            ForEach(matchingEntries) { entry in
                                let included = !excludedIDs.contains(entry.id)
                                Button {
                                    if included { excludedIDs.insert(entry.id) } else { excludedIDs.remove(entry.id) }
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(included ? Color.fern : .secondary)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(entry.body.isEmpty ? entry.title : entry.body)
                                                .font(.subheadline)
                                                .foregroundStyle(Color.primary)
                                                .lineLimit(2)
                                            Text(
                                                entry.date.formatted(date: .abbreviated, time: .omitted) + " · "
                                                    + L(entry.kind.singularLabel)
                                            )
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                } header: {
                    Text(L("Entries")).font(.headline).foregroundStyle(Color.primary)
                } footer: {
                    Text(L("PDF files are unencrypted once exported. Save or print in a private location."))
                }

                Section {
                    Button {
                        exportBook()
                    } label: {
                        HStack {
                            Spacer()
                            if rendering {
                                ProgressView()
                            } else {
                                Label(L("Export PDF"), systemImage: "doc.richtext")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(rendering || selectedEntries.isEmpty)
                    .accessibilityIdentifier("exportJourneyBookPDF")
                    if !errorMessage.isEmpty {
                        Text(L(errorMessage)).foregroundStyle(Color.berry)
                    }
                }
            }
            .paperList()
            .navigationTitle(L("Journey book"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Export PDF")) { exportBook() }
                        .disabled(rendering || selectedEntries.isEmpty)
                }
            }
            .fileExporter(
                isPresented: $exporting,
                document: pdfDocument,
                contentType: .pdf,
                defaultFilename: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "JourneyBook" : title.trimmingCharacters(in: .whitespacesAndNewlines)
            ) { result in
                if case .failure = result {
                    errorMessage = "Couldn’t save the file. Try again."
                }
                pdfDocument = nil
            }
    }

    private func exportBook() {
        guard !rendering else { return }
        rendering = true
        errorMessage = ""
        let entries = selectedEntries
        let bookTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let fromStr = min(startDate, endDate).formatted(date: .abbreviated, time: .omitted)
        let toStr = max(startDate, endDate).formatted(date: .abbreviated, time: .omitted)
        let subtitle = "\(fromStr) – \(toStr)  ·  \(entries.count) \(L("entries"))"
        let space = journal.space
        let cal = calendar
        Task {
            defer { rendering = false }
            let data = await Task.detached(priority: .userInitiated) {
                JourneyBookPDF.render(
                    entries: entries, title: bookTitle, subtitle: subtitle, space: space, calendar: cal)
            }.value
            guard !data.isEmpty else {
                errorMessage = "Couldn’t save the file. Try again."
                return
            }
            pdfDocument = ExportFile(data)
            exporting = true
        }
    }
}
