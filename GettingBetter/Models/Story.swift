import CoreGraphics
import CoreText
import Foundation
import ImageIO

/// A single chronological entry in the unified Story timeline.
struct StoryEntry: Identifiable, Equatable, Sendable {
    enum Kind: String, CaseIterable, Identifiable, Sendable {
        case memory = "Memories"
        case photo = "Photos"
        case milestone = "Milestones"
        case victory = "Victories"
        case reflection = "Reflections"
        case capsule = "Time capsules"

        var id: String { rawValue }

        var singularLabel: String {
            switch self {
            case .memory: "Memory"
            case .photo: "Keepsake"
            case .milestone: "Milestone"
            case .victory: "Personal victory"
            case .reflection: "Reflection"
            case .capsule: "Time capsule"
            }
        }

        var icon: String {
            switch self {
            case .memory: "heart.fill"
            case .photo: "photo.fill"
            case .milestone: "flag.fill"
            case .victory: "sparkles"
            case .reflection: "text.quote"
            case .capsule: "envelope.open.fill"
            }
        }
    }

    let id: String
    let date: Date
    let kind: Kind
    let title: String
    let body: String
    let subtitle: String?
    let photo: Data?
    let photoID: UUID?
    let goalID: UUID?
    let sourceID: UUID?
    var voiceNote: Data?
}

/// Unified chronological story aggregating memories, photos, milestones, victories, reflections, and unlocked capsules.
struct StoryTimeline: Sendable {
    struct MonthGroup: Identifiable, Sendable {
        let id: String
        let date: Date
        let entries: [StoryEntry]
    }

    let entries: [StoryEntry]

    init(
        archive: Archive,
        space: HomeSpace,
        goalID: UUID? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        var result: [StoryEntry] = []
        let goals = goalID == nil ? archive.goals : archive.goals.filter { $0.id == goalID }
        let goalNames = Dictionary(uniqueKeysWithValues: archive.goals.map { ($0.id, $0.title) })

        for goal in goals {
            for memory in goal.memories ?? [] where memory.date <= now {
                let text = memory.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                result.append(
                    StoryEntry(
                        id: "memory-\(memory.id.uuidString)",
                        date: memory.date,
                        kind: .memory,
                        title: L("Memory"),
                        body: text,
                        subtitle: goal.title,
                        photo: nil,
                        photoID: nil,
                        goalID: goal.id,
                        sourceID: memory.id, voiceNote: memory.voiceNote))
            }

            if goal.tracking != .gentle {
                let anchor = goal.gardenStart(calendar: calendar)
                if anchor <= now {
                    let labels = space.labels(streakFree: false)
                    result.append(
                        StoryEntry(
                            id: "milestone-\(goal.id.uuidString)-0",
                            date: anchor,
                            kind: .milestone,
                            title: L(labels[0]),
                            body: L(HomeSpace.milestones[0]),
                            subtitle: goal.title,
                            photo: nil,
                            photoID: nil,
                            goalID: goal.id,
                            sourceID: goal.id))
                    for (index, step) in Growth.steps.enumerated() {
                        guard let date = calendar.date(byAdding: step.0, value: step.1, to: anchor), date <= now else {
                            break
                        }
                        let stageIndex = min(index + 1, labels.count - 1)
                        let timeIndex = min(index + 1, HomeSpace.milestones.count - 1)
                        result.append(
                            StoryEntry(
                                id: "milestone-\(goal.id.uuidString)-\(stageIndex)",
                                date: date,
                                kind: .milestone,
                                title: L(labels[stageIndex]),
                                body: L(HomeSpace.milestones[timeIndex]),
                                subtitle: goal.title,
                                photo: nil,
                                photoID: nil,
                                goalID: goal.id,
                                sourceID: goal.id))
                    }
                }
            }
        }

        for item in archive.keepsakes {
            if let goalID, let itemGoal = item.goal, itemGoal != goalID { continue }
            guard let date = item.createdAt, date <= now else { continue }
            result.append(
                StoryEntry(
                    id: "keepsake-\(item.id.uuidString)",
                    date: date,
                    kind: .photo,
                    title: item.name,
                    body: item.note,
                    subtitle: item.goal.flatMap { goalNames[$0] },
                    photo: item.photo,
                    photoID: item.photo == nil ? nil : item.id,
                    goalID: item.goal,
                    sourceID: item.id))
        }

        if goalID == nil {
            for checkIn in archive.checkIns where checkIn.date <= now {
                let victory = checkIn.gratitudeNote.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !victory.isEmpty else { continue }
                let moodText = checkIn.mood.map { L($0.label) }
                result.append(
                    StoryEntry(
                        id: "victory-\(checkIn.id.uuidString)",
                        date: checkIn.date,
                        kind: .victory,
                        title: L("Personal victory"),
                        body: victory,
                        subtitle: moodText,
                        photo: nil,
                        photoID: nil,
                        goalID: nil,
                        sourceID: checkIn.id))
            }

            for session in archive.recentSessions where session.date <= now {
                let notes = (session.reflections ?? [])
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                guard !notes.isEmpty else { continue }
                let exerciseTitle =
                    Exercise(rawValue: session.techniqueRaw)?.guide.title
                    ?? (session.techniqueRaw == "grounding" ? "Sensory grounding" : "Guided breathing")
                result.append(
                    StoryEntry(
                        id: "reflection-\(session.id.uuidString)",
                        date: session.date,
                        kind: .reflection,
                        title: L(exerciseTitle),
                        body: notes.joined(separator: "\n"),
                        subtitle: nil,
                        photo: nil,
                        photoID: nil,
                        goalID: nil,
                        sourceID: session.id))
            }
        }

        for capsule in archive.timeCapsules ?? [] where capsule.isUnlocked(at: now) {
            if let goalID, let capsuleGoal = capsule.goalID, capsuleGoal != goalID { continue }
            let displayDate = min(now, capsule.openedAt ?? capsule.unlockDate)
            let body = capsule.letter.trimmingCharacters(in: .whitespacesAndNewlines)
            result.append(
                StoryEntry(
                    id: "capsule-\(capsule.id.uuidString)",
                    date: displayDate,
                    kind: .capsule,
                    title: capsule.title.isEmpty ? L("Time capsule") : capsule.title,
                    body: body.isEmpty && capsule.voiceNote != nil ? L("Voice recording") : body,
                    subtitle: capsule.goalID.flatMap { goalNames[$0] },
                    photo: capsule.photo,
                    photoID: capsule.photo == nil ? nil : capsule.id,
                    goalID: capsule.goalID,
                    sourceID: capsule.id))
        }

        result.sort { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.id < rhs.id
        }
        entries = result
    }

    func filtered(by kind: StoryEntry.Kind?) -> [StoryEntry] {
        guard let kind else { return entries }
        return entries.filter { $0.kind == kind }
    }

    func grouped(by kind: StoryEntry.Kind? = nil, calendar: Calendar = .current, search: String = "") -> [MonthGroup] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let items = filtered(by: kind).filter {
            query.isEmpty || $0.title.localizedStandardContains(query) || $0.body.localizedStandardContains(query)
        }
        var groups: [MonthGroup] = []
        var currentKey: String?
        var currentDate = Date()
        var bucket: [StoryEntry] = []

        func flush() {
            guard let key = currentKey, !bucket.isEmpty else { return }
            groups.append(MonthGroup(id: key, date: currentDate, entries: bucket))
            bucket = []
        }

        for entry in items {
            let comps = calendar.dateComponents([.year, .month], from: entry.date)
            let year = comps.year ?? 0
            let month = comps.month ?? 1
            let key = "\(year)-\(month)"
            if key != currentKey {
                flush()
                currentKey = key
                currentDate = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? entry.date
            }
            bucket.append(entry)
        }
        flush()
        return groups
    }
}

/// Strictly opt-in "On this day" memories from previous calendar years.
enum OnThisDay {
    struct Item: Identifiable, Equatable, Sendable {
        let id: String
        let date: Date
        let yearsAgo: Int
        let title: String
        let body: String
        let photo: Data?
        let photoID: UUID?
        let goalTitle: String?
    }

    private static func matchesAnniversary(
        date: Date,
        now: Date,
        calendar: Calendar
    ) -> Int? {
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        let entry = calendar.dateComponents([.year, .month, .day], from: date)
        guard let thisYear = today.year, let entryYear = entry.year, entryYear < thisYear,
            let thisMonth = today.month, let thisDay = today.day,
            let entryMonth = entry.month, let entryDay = entry.day
        else { return nil }
        if entryMonth == thisMonth && entryDay == thisDay {
            return thisYear - entryYear
        }
        // Surface Feb 29 opt-in memories on Feb 28 in non-leap years.
        if entryMonth == 2 && entryDay == 29 && thisMonth == 2 && thisDay == 28 {
            let feb = calendar.date(from: DateComponents(year: thisYear, month: 2, day: 1))
            let daysInFeb = feb.flatMap { calendar.range(of: .day, in: .month, for: $0)?.count } ?? 28
            if daysInFeb == 28 { return thisYear - entryYear }
        }
        return nil
    }

    static func items(in archive: Archive, now: Date = Date(), calendar: Calendar = .current) -> [Item] {
        guard archive.onThisDayEnabled ?? true else { return [] }
        let goalNames = Dictionary(uniqueKeysWithValues: archive.goals.map { ($0.id, $0.title) })
        var matches: [Item] = []

        for goal in archive.goals {
            for memory in goal.memories ?? [] where memory.revisitOnThisDay == true {
                guard let years = matchesAnniversary(date: memory.date, now: now, calendar: calendar) else { continue }
                let text = memory.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                matches.append(
                    Item(
                        id: "otd-memory-\(memory.id.uuidString)",
                        date: memory.date,
                        yearsAgo: years,
                        title: L("Memory"),
                        body: text,
                        photo: nil,
                        photoID: nil,
                        goalTitle: goal.title))
            }
        }

        for keepsake in archive.keepsakes where keepsake.revisitOnThisDay == true {
            guard let createdAt = keepsake.createdAt,
                let years = matchesAnniversary(date: createdAt, now: now, calendar: calendar)
            else { continue }
            matches.append(
                Item(
                    id: "otd-keepsake-\(keepsake.id.uuidString)",
                    date: createdAt,
                    yearsAgo: years,
                    title: keepsake.name,
                    body: keepsake.note,
                    photo: keepsake.photo,
                    photoID: keepsake.photo == nil ? nil : keepsake.id,
                    goalTitle: keepsake.goal.flatMap { goalNames[$0] }))
        }

        return matches.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.id < rhs.id
        }
    }
}

/// Private, non-judgmental yearly reflection snapshot.
struct YearInReview: Equatable, Sendable {
    struct RankedCount: Equatable, Sendable, Identifiable {
        let id: String
        let label: String
        let count: Int
    }

    struct Highlight: Equatable, Sendable, Identifiable {
        let id: String
        let date: Date
        let title: String
        let body: String
    }

    let year: Int
    let checkInCount: Int
    let practiceCount: Int
    let practiceMinutes: Int
    let moodCounts: [RankedCount]
    let topEmotions: [RankedCount]
    let helpfulPractices: [RankedCount]
    let milestones: [Highlight]
    let memories: [Highlight]
    let victories: [Highlight]
    let photos: [Keepsake]

    var isEmpty: Bool {
        checkInCount == 0 && practiceCount == 0 && milestones.isEmpty && memories.isEmpty && victories.isEmpty
            && photos.isEmpty
    }

    static func availableYears(in archive: Archive, now: Date = Date(), calendar: Calendar = .current) -> [Int] {
        var years = Set<Int>()
        let currentYear = calendar.component(.year, from: now)
        years.insert(currentYear)
        for checkIn in archive.checkIns where checkIn.date <= now {
            years.insert(calendar.component(.year, from: checkIn.date))
        }
        for session in archive.recentSessions where session.date <= now {
            years.insert(calendar.component(.year, from: session.date))
        }
        for goal in archive.goals {
            if goal.startDate <= now {
                years.insert(calendar.component(.year, from: goal.gardenStart(calendar: calendar)))
            }
            for memory in goal.memories ?? [] where memory.date <= now {
                years.insert(calendar.component(.year, from: memory.date))
            }
        }
        for keepsake in archive.keepsakes {
            if let created = keepsake.createdAt, created <= now {
                years.insert(calendar.component(.year, from: created))
            }
        }
        return years.filter { $0 <= currentYear }.sorted(by: >)
    }

    init(archive: Archive, year: Int, space: HomeSpace, now: Date = Date(), calendar: Calendar = .current) {
        self.year = year
        let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? .distantPast
        let nextYear = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) ?? .distantFuture
        let end = min(now, nextYear)
        let inYear: (Date) -> Bool = { $0 >= start && $0 < nextYear && $0 <= end }

        var checkIns = 0
        var moods: [MoodRating: Int] = [:]
        var emotions: [String: Int] = [:]
        var victoryItems: [Highlight] = []

        for entry in archive.checkIns where inYear(entry.date) {
            checkIns += 1
            if let mood = entry.mood { moods[mood, default: 0] += 1 }
            for emotion in entry.emotions ?? [] where !emotion.isEmpty {
                emotions[emotion, default: 0] += 1
            }
            let note = entry.gratitudeNote.trimmingCharacters(in: .whitespacesAndNewlines)
            if !note.isEmpty {
                victoryItems.append(
                    Highlight(
                        id: "yr-victory-\(entry.id.uuidString)",
                        date: entry.date,
                        title: entry.mood.map { L($0.label) } ?? L("Personal victory"),
                        body: note))
            }
        }
        checkInCount = checkIns
        moodCounts = MoodRating.allCases.reversed().compactMap { mood in
            guard let count = moods[mood], count > 0 else { return nil }
            return RankedCount(id: "\(mood.rawValue)", label: mood.label, count: count)
        }
        topEmotions = emotions
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(5)
            .map { RankedCount(id: $0.key, label: $0.key, count: $0.value) }
        victories = victoryItems.sorted { $0.date > $1.date }

        var sessions = 0
        var totalSeconds = 0
        var helpful: [Exercise: Int] = [:]
        for session in archive.recentSessions where inYear(session.date) {
            sessions += 1
            totalSeconds += max(0, session.durationSeconds)
            if session.helped == true, let exercise = Exercise(rawValue: session.techniqueRaw) {
                helpful[exercise, default: 0] += 1
            }
        }
        practiceCount = sessions
        practiceMinutes = totalSeconds / 60
        helpfulPractices = helpful
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }
            .prefix(4)
            .map { RankedCount(id: $0.key.rawValue, label: $0.key.guide.title, count: $0.value) }

        var milestoneItems: [Highlight] = []
        var memoryItems: [Highlight] = []
        let labels = space.labels(streakFree: false)
        for goal in archive.goals {
            if goal.tracking != .gentle {
                let anchor = goal.gardenStart(calendar: calendar)
                if inYear(anchor) {
                    milestoneItems.append(
                        Highlight(
                            id: "yr-ms-\(goal.id.uuidString)-0",
                            date: anchor,
                            title: L(labels[0]),
                            body: goal.title + " · " + L(HomeSpace.milestones[0])))
                }
                for (index, step) in Growth.steps.enumerated() {
                    guard let date = calendar.date(byAdding: step.0, value: step.1, to: anchor), date <= end else {
                        break
                    }
                    guard inYear(date) else { continue }
                    let stageIndex = min(index + 1, labels.count - 1)
                    let timeIndex = min(index + 1, HomeSpace.milestones.count - 1)
                    milestoneItems.append(
                        Highlight(
                            id: "yr-ms-\(goal.id.uuidString)-\(stageIndex)",
                            date: date,
                            title: L(labels[stageIndex]),
                            body: goal.title + " · " + L(HomeSpace.milestones[timeIndex])))
                }
            }
            for memory in goal.memories ?? [] where inYear(memory.date) {
                let text = memory.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                memoryItems.append(
                    Highlight(
                        id: "yr-mem-\(memory.id.uuidString)",
                        date: memory.date,
                        title: goal.title,
                        body: text))
            }
        }
        milestones = milestoneItems.sorted { $0.date > $1.date }
        memories = memoryItems.sorted { $0.date > $1.date }
        photos = archive.keepsakes.filter { item in
            item.photo != nil && !item.memorial && (item.createdAt.map(inYear) ?? false)
        }
    }
}

/// Pure CoreGraphics + CoreText PDF renderer for printable Journey Books. Runs on iOS and macOS host tests.
enum JourneyBookPDF {
    private static let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)  // US Letter (8.5 × 11 in)
    private static let margin: CGFloat = 54
    private static let contentWidth: CGFloat = 612 - 108

    private static func cgColor(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        return CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, alpha])!
    }

    private static func makeFont(name: String, size: CGFloat) -> CTFont {
        CTFontCreateWithName(name as CFString, size, nil)
    }

    private static func attributed(_ string: String, font: CTFont, color: CGColor, lineSpacing: CGFloat = 3)
        -> NSAttributedString
    {
        var spacing = lineSpacing
        let style = withUnsafePointer(to: &spacing) { ptr in
            var setting = CTParagraphStyleSetting(
                spec: .lineSpacingAdjustment,
                valueSize: MemoryLayout<CGFloat>.size,
                value: ptr)
            return CTParagraphStyleCreate(&setting, 1)
        }
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): style,
        ]
        return NSAttributedString(string: string, attributes: attrs)
    }

    private static func measureHeight(_ text: NSAttributedString, width: CGFloat) -> CGFloat {
        let framesetter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(
            framesetter, CFRange(location: 0, length: text.length), nil,
            CGSize(width: width, height: .greatestFiniteMagnitude), nil)
        return ceil(size.height)
    }

    private static func drawText(_ text: NSAttributedString, in rect: CGRect, context: CGContext) {
        let framesetter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
        let path = CGPath(rect: rect, transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: text.length), path, nil)
        CTFrameDraw(frame, context)
    }

    private static func decodeThumbnail(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 900,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func render(
        entries: [StoryEntry],
        title: String,
        subtitle: String,
        space: HomeSpace,
        calendar: Calendar = .current
    ) -> Data {
        let output = NSMutableData()
        var mediaBox = pageRect
        guard let consumer = CGDataConsumer(data: output as CFMutableData),
            let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
        else { return Data() }

        let palette = space.palette(holiday: .ordinary, dark: false)
        let fern = cgColor(palette.fern)
        let berry = cgColor(palette.berry)
        let paper = cgColor(palette.paper)
        let ink = cgColor(0x1D2826)
        let muted = cgColor(0x52625E)
        let rule = cgColor(palette.fern, alpha: 0.22)

        let titleFont = makeFont(name: "Georgia-Bold", size: 26)
        let monthFont = makeFont(name: "Georgia-Bold", size: 15)
        let headingFont = makeFont(name: "HelveticaNeue-Medium", size: 12.5)
        let metaFont = makeFont(name: "HelveticaNeue", size: 9.5)
        let bodyFont = makeFont(name: "HelveticaNeue", size: 11)

        var pageNumber = 0
        var cursorY: CGFloat = pageRect.height - margin

        func drawFooter() {
            let footerText = attributed(
                "\(title)  ·  \(pageNumber)", font: metaFont, color: muted, lineSpacing: 0)
            let rect = CGRect(x: margin, y: 24, width: contentWidth, height: 16)
            drawText(footerText, in: rect, context: context)
        }

        func beginPage() {
            if pageNumber > 0 {
                drawFooter()
                context.endPDFPage()
            }
            pageNumber += 1
            context.beginPDFPage(nil)
            cursorY = pageRect.height - margin
        }

        func ensureSpace(_ needed: CGFloat) {
            if cursorY - needed < margin + 16 {
                beginPage()
            }
        }

        beginPage()

        // Cover header card
        let headerHeight: CGFloat = 114
        let headerRect = CGRect(x: margin, y: cursorY - headerHeight, width: contentWidth, height: headerHeight)
        let headerPath = CGPath(roundedRect: headerRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        context.saveGState()
        context.setFillColor(paper)
        context.addPath(headerPath)
        context.fillPath()
        context.setStrokeColor(rule)
        context.setLineWidth(1)
        context.addPath(headerPath)
        context.strokePath()
        context.restoreGState()

        // Accent bar
        let accentRect = CGRect(x: margin + 20, y: cursorY - 26, width: 42, height: 4)
        context.setFillColor(fern)
        context.fill(accentRect)

        let coverTitle = attributed(title.isEmpty ? L("Your story") : title, font: titleFont, color: fern, lineSpacing: 2)
        drawText(
            coverTitle,
            in: CGRect(x: margin + 20, y: cursorY - 72, width: contentWidth - 40, height: 40),
            context: context)

        let coverSub = attributed(subtitle, font: bodyFont, color: muted, lineSpacing: 2)
        drawText(
            coverSub,
            in: CGRect(x: margin + 20, y: cursorY - 104, width: contentWidth - 40, height: 28),
            context: context)

        cursorY -= (headerHeight + 24)

        // Chronological order (oldest to newest reads naturally as a printed book)
        let chronological = entries.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date < rhs.date }
            return lhs.id < rhs.id
        }

        if chronological.isEmpty {
            let empty = attributed(L("No entries selected."), font: bodyFont, color: muted)
            let h = measureHeight(empty, width: contentWidth)
            drawText(empty, in: CGRect(x: margin, y: cursorY - h, width: contentWidth, height: h), context: context)
        } else {
            var lastMonthKey: String?
            for entry in chronological {
                let comps = calendar.dateComponents([.year, .month], from: entry.date)
                let monthKey = "\(comps.year ?? 0)-\(comps.month ?? 0)"
                if monthKey != lastMonthKey {
                    lastMonthKey = monthKey
                    let monthDate =
                        calendar.date(from: DateComponents(year: comps.year, month: comps.month, day: 1)) ?? entry.date
                    let monthStr = monthDate.formatted(.dateTime.month(.wide).year())
                    let monthAttr = attributed(monthStr, font: monthFont, color: fern, lineSpacing: 2)
                    let monthH = measureHeight(monthAttr, width: contentWidth)
                    ensureSpace(monthH + 54)
                    drawText(
                        monthAttr,
                        in: CGRect(x: margin, y: cursorY - monthH, width: contentWidth, height: monthH),
                        context: context)
                    cursorY -= (monthH + 6)
                    context.setStrokeColor(rule)
                    context.setLineWidth(0.75)
                    context.move(to: CGPoint(x: margin, y: cursorY))
                    context.addLine(to: CGPoint(x: margin + contentWidth, y: cursorY))
                    context.strokePath()
                    cursorY -= 12
                }

                let dateStr = entry.date.formatted(date: .abbreviated, time: .omitted)
                var metaParts = [dateStr, L(entry.kind.singularLabel)]
                if let sub = entry.subtitle, !sub.isEmpty { metaParts.append(sub) }
                let metaAttr = attributed(metaParts.joined(separator: "  ·  "), font: metaFont, color: berry, lineSpacing: 1)
                let titleAttr = attributed(entry.title, font: headingFont, color: ink, lineSpacing: 2)
                let bodyAttr =
                    entry.body.isEmpty
                    ? nil
                    : attributed(entry.body, font: bodyFont, color: ink, lineSpacing: 3)

                let metaH = measureHeight(metaAttr, width: contentWidth)
                let titleH = measureHeight(titleAttr, width: contentWidth)
                let bodyH = bodyAttr.map { measureHeight($0, width: contentWidth) } ?? 0

                let image = entry.photo.flatMap(decodeThumbnail)
                var drawSize = CGSize.zero
                if let image {
                    let maxW = min(contentWidth, 280)
                    let maxH: CGFloat = 190
                    let scale = min(maxW / CGFloat(image.width), maxH / CGFloat(image.height), 1)
                    drawSize = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
                }

                let entryHeight =
                    metaH + 2 + titleH + (bodyH > 0 ? 4 + bodyH : 0) + (drawSize.height > 0 ? 8 + drawSize.height : 0)
                    + 16
                ensureSpace(min(entryHeight, pageRect.height - margin * 2 - 20))

                drawText(
                    metaAttr,
                    in: CGRect(x: margin, y: cursorY - metaH, width: contentWidth, height: metaH),
                    context: context)
                cursorY -= (metaH + 2)

                drawText(
                    titleAttr,
                    in: CGRect(x: margin, y: cursorY - titleH, width: contentWidth, height: titleH),
                    context: context)
                cursorY -= (titleH + 4)

                if let bodyAttr, bodyH > 0 {
                    drawText(
                        bodyAttr,
                        in: CGRect(x: margin, y: cursorY - bodyH, width: contentWidth, height: bodyH),
                        context: context)
                    cursorY -= (bodyH + 4)
                }

                if let image, drawSize.height > 0 {
                    ensureSpace(drawSize.height + 10)
                    let imgRect = CGRect(
                        x: margin, y: cursorY - drawSize.height - 4,
                        width: drawSize.width, height: drawSize.height)
                    context.saveGState()
                    let clip = CGPath(roundedRect: imgRect, cornerWidth: 8, cornerHeight: 8, transform: nil)
                    context.addPath(clip)
                    context.clip()
                    context.draw(image, in: imgRect)
                    context.restoreGState()
                    cursorY -= (drawSize.height + 10)
                }

                cursorY -= 10
            }
        }

        drawFooter()
        context.endPDFPage()
        context.closePDF()
        return output as Data
    }
}
