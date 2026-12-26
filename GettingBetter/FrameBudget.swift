#if targetEnvironment(simulator) || GARDEN_DEVICE_TEST
import Combine
import RealityKit
import SwiftUI
import os

/// Moves the current screen the way a finger would and times the main thread's work for every frame.
///
/// UI tests can't time this from outside: XCUITest reads the whole screen on the app's main thread around
/// each gesture, which costs more than the work being measured. Tests start a run with a Darwin notification
/// and read the report from the file named in GARDEN_TEST_FRAMES. Tests/device.sh runs the same thing on an iPhone
/// in a separate app. Never compiled into the app people use.
@MainActor final class FrameBudget {
    struct Report: Codable {
        var frames = 0
        var worst = 0.0
        var worstFrame = 0
        var over = 0
        var late = 0
        var models = 0
        var triangles = 0
        var touched = 0
        var peakLooseSnow = 0
        /// How often the screen moved and the garden drew, per second.
        var fps = 0.0
        var drawn = 0.0
    }

    static let shared = FrameBudget()
    // 120 frames a second leave 8.3 ms each. The simulator draws 60, so every frame there moves only as far
    // as one of those 120 would. The run takes twice as long but each frame has the right amount to do.
    private static let rate = 120.0
    private static let budget = 1000 / rate
    #if targetEnvironment(simulator)
    private static let refresh = 60.0
    #else
    private static let refresh = rate
    #endif

    enum Run { case scroll, garden, watch }
    var journal: Journal?
    var scrubMoment: ((Double) -> Void)?
    private var completion: ((Report) -> Void)?
    private var drawing: (any Cancellable)?
    private var drawn = 0
    private var link: UIUpdateLink?
    private var move: ((_ frame: Int) -> Bool)?
    private var report = Report()
    private var frame = 0
    private var moving = false
    private var wasMoving = false
    private var awake: OSAllocatedUnfairLock<Bool>?
    private var began = 0.0
    private var frameStart = 0.0
    private var previous = 0.0
    private var steps = 0
    private var stepping = 0.0

    func listen(to journal: Journal) {
        guard ProcessInfo.processInfo.environment["GARDEN_TEST_FRAMES"] != nil else { return }
        self.journal = journal
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterAddObserver(
            center, nil, { _, _, _, _, _ in Task { @MainActor in FrameBudget.shared.scrub() } },
            "gettingbetter.frames.scrub" as CFString, nil, .deliverImmediately)
        CFNotificationCenterAddObserver(
            center, nil, { _, _, _, _, _ in Task { @MainActor in FrameBudget.shared.scroll() } },
            "gettingbetter.frames.scroll" as CFString, nil, .deliverImmediately)
        CFNotificationCenterAddObserver(
            center, nil, { _, _, _, _, _ in Task { @MainActor in FrameBudget.shared.playInGarden() } },
            "gettingbetter.frames.garden" as CFString, nil, .deliverImmediately)
        CFNotificationCenterAddObserver(
            center, nil, { _, _, _, _, _ in Task { @MainActor in FrameBudget.shared.watch() } },
            "gettingbetter.frames.watch" as CFString, nil, .deliverImmediately)
    }

    func measure(_ run: Run) async -> Report {
        await withCheckedContinuation { continuation in
            completion = { continuation.resume(returning: $0) }
            switch run {
            case .scroll: scroll()
            case .garden: playInGarden()
            case .watch: watch()
            }
        }
    }

    private var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }

    /// Flick down for a second and a half, or to the end, then back to the top.
    private func scroll() {
        guard let window else { return finish() }
        var view = window.hitTest(CGPoint(x: window.bounds.midX, y: window.bounds.midY), with: nil)
        while let current = view {
            // Skip horizontal pages inside the content, such as the calendar's months.
            if let scroll = current as? UIScrollView, scroll.bounds.width > window.bounds.width * 0.9 { break }
            view = current.superview
        }
        guard let scroll = view as? UIScrollView else { return finish() }
        let top = -scroll.adjustedContentInset.top
        let turn = Int(1.5 * Self.rate)
        var falling = true
        run(in: window) { frame in
            let bottom = max(top, scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height)
            let distance = (falling ? 3000 : -3000) / Self.rate
            let next = min(bottom, max(top, scroll.contentOffset.y + distance))
            // Offsets snap to whole pixels, so ignore any smaller difference. A still screen can't drop a frame.
            self.moving = abs(next - scroll.contentOffset.y) > 0.5
            scroll.contentOffset.y = next
            if falling {
                falling = frame < turn && next < bottom
                return true
            }
            return next > top
        }
    }

    /// Sweep the full timeline in both directions, one second each way.
    private func scrub() {
        guard let window, let scrubMoment else { return finish() }
        run(in: window) { frame in
            scrubMoment(abs(1 - Double(frame) / Self.rate))
            return frame < Int(Self.rate * 2)
        }
    }

    /// Time an animation that plays by itself.
    private func watch() {
        guard let window else { return finish() }
        run(in: window) { $0 < Int(2 * Self.rate) }
    }

    /// Turn and zoom the island while touching what's on it and watering it. Each watering saves the journal.
    private func playInGarden() {
        func find(_ view: UIView) -> Diorama? {
            if let garden = view as? Diorama { return garden }
            for child in view.subviews { if let garden = find(child) { return garden } }
            return nil
        }
        guard let window, let journal, let garden = find(window) else { return finish() }
        let length = Int(2 * Self.rate)
        drawing = garden.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.drawn += 1 }
        run(in: window) { frame in
            garden.turn(by: 400 / Self.rate)
            garden.zoom(by: frame <= length / 2 ? 1.006 : 1 / 1.006)
            if frame % 60 == 1 { journal.data.waterCount += 1 }
            if frame % 20 == 10 {
                let angle = CGFloat(frame), reach = garden.bounds.height * 0.2
                let point = CGPoint(
                    x: garden.bounds.midX + cos(angle) * reach, y: garden.bounds.midY + sin(angle) * reach)
                if garden.touch(point) != nil { self.report.touched += 1 }
            }
            if frame % 20 == 18 {
                self.report.peakLooseSnow = max(self.report.peakLooseSnow, garden.looseSnowCount)
            }
            return frame < length
        }
        func count(_ entity: Entity) {
            if let mesh = entity.components[ModelComponent.self]?.mesh {
                report.models += 1
                for part in mesh.contents.models.flatMap(\.parts) {
                    report.triangles += (part.triangleIndices?.count ?? 0) / 3
                }
            }
            entity.children.forEach(count)
        }
        garden.scene.anchors.forEach(count)
    }

    private func run(in window: UIWindow, move: @escaping (Int) -> Bool) {
        report = Report()
        steps = 0
        stepping = 0
        frame = 0
        moving = false
        drawn = 0
        self.move = move
        #if targetEnvironment(simulator)
        keepProcessorAwake()
        #endif
        began = 0
        let link = UIUpdateLink(view: window)
        link.addAction(to: .beforeEventDispatch) { [weak self] _, _ in self?.startFrame() }
        link.addAction(to: .beforeCADisplayLinkDispatch) { [weak self] _, _ in self?.advance() }
        link.addAction(to: .afterCATransactionCommit) { [weak self] _, _ in self?.endFrame() }
        link.requiresContinuousUpdates = true
        let rate = Float(Self.rate)
        link.preferredFrameRateRange = CAFrameRateRange(minimum: rate, maximum: rate, preferred: rate)
        link.isEnabled = true
        self.link = link
    }

    /// A mostly idle Mac slows its processor until the same work takes twice as long. An iPhone speeds up while
    /// scrolling instead. One busy thread holds the Mac at full speed so the timings compare like with like.
    private func keepProcessorAwake() {
        let running = OSAllocatedUnfairLock(initialState: true)
        awake = running
        let thread = Thread {
            let limit = CACurrentMediaTime() + 15
            while running.withLock({ $0 }), CACurrentMediaTime() < limit {}
        }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func startFrame() {
        previous = frameStart
        frameStart = CACurrentMediaTime()
    }

    private func advance() {
        guard let move else { return }
        guard began > 0 else {
            // Counting the garden's triangles happens before this frame. Start clean on the next one.
            began = CACurrentMediaTime()
            drawn = 0
            return
        }
        guard previous >= began else { return }
        let gap = frameStart - previous
        frame += 1
        wasMoving = moving
        moving = true
        if !move(frame) { self.move = nil }
        guard moving else { return }
        report.frames += 1
        // Work outside the frame, such as preparing the next row, shows up as a missed one.
        if wasMoving {
            steps += 1
            stepping += gap
            if gap > 1.5 / Self.refresh { report.late += 1 }
        }
    }

    private func endFrame() {
        guard began > 0, frame > 0 else { return }
        if moving {
            let work = (CACurrentMediaTime() - frameStart) * 1000
            if work > report.worst {
                report.worst = work
                report.worstFrame = frame
            }
            if work > Self.budget { report.over += 1 }
        }
        if move == nil { finish() }
    }

    private func finish() {
        link?.isEnabled = false
        link = nil
        awake?.withLock { $0 = false }
        awake = nil
        if stepping > 0 { report.fps = Double(steps) / stepping }
        if drawing != nil, began > 0 { report.drawn = Double(drawn) / (CACurrentMediaTime() - began) }
        drawing = nil
        completion?(report)
        completion = nil
        guard let path = ProcessInfo.processInfo.environment["GARDEN_TEST_FRAMES"] else { return }
        try? JSONEncoder().encode(report).write(to: URL(filePath: path), options: .atomic)
    }
}

#if GARDEN_DEVICE_TEST
/// Opens every screen in turn, moves it, and prints what it measured. Touch isn't needed.
struct SmoothnessRun: View {
    private enum Screen: String, CaseIterable {
        case garden = "Garden", tools = "Tools", plan = "My Plan"
        case relax = "Relax", collection = "Collection", insights = "Insights", details = "Journey details"
        case history = "Practice history", settings = "Settings", checkIn = "Check-in", celebration = "Celebration"
        case keepsake = "Keepsake editor", support = "Support", resources = "Professional resources"

        var runs: [FrameBudget.Run] {
            switch self {
            case .garden: [.garden, .scroll, .scroll]
            case .relax: [.garden]
            // The first scroll creates rows, so time it separately.
            default: [.scroll, .scroll]
            }
        }
    }

    @Environment(Journal.self) private var journal
    @State private var screen = Screen.garden
    @State private var finished = false

    var body: some View {
        ZStack {
            if finished {
                Text(verbatim: "Finished")
            } else {
                content
            }
        }.task { await run() }
    }

    @ViewBuilder private var content: some View {
        switch screen {
        case .garden, .tools, .plan: ContentView()
        case .relax: Relax()
        case .checkIn: CheckInSheet()
        case .celebration: if let goal = journal.active { Celebration(goal: goal) }
        case .keepsake: if let item = journal.data.keepsakes.first(where: { $0.photo != nil }) { KeepsakeEditor(item: item) }
        default: NavigationStack { pushed }
        }
    }

    @ViewBuilder private var pushed: some View {
        switch screen {
        case .collection: Discoveries(land: Landscape(journal, now: Date()))
        case .insights: History()
        case .details: if let goal = journal.active { GoalDetails(id: goal.id) }
        case .history: PracticeHistory()
        case .settings: Settings()
        case .support: Support()
        default: Directory()
        }
    }

    private func run() async {
        let info = ProcessInfo.processInfo
        UIApplication.shared.isIdleTimerDisabled = true
        FrameBudget.shared.journal = journal
        say("START iOS \(info.operatingSystemVersionString), \(UIScreen.main.maximumFramesPerSecond) Hz, "
            + "low power \(info.isLowPowerModeEnabled), heat \(info.thermalState.rawValue), "
            + "\(Bundle.main.bundleIdentifier ?? "")")
        let marks = OSSignposter(subsystem: "gettingbetter.frames", category: .pointsOfInterest)
        for next in Screen.allCases {
            screen = next
            switch next {
            case .tools: journal.destination = .tools
            case .plan: journal.destination = .plan
            default: journal.destination = .garden
            }
            for run in next.runs {
                try? await Task.sleep(for: .seconds(1.2))
                let mark = marks.beginInterval("Moving", "\(next.rawValue, privacy: .public)")
                let r = await FrameBudget.shared.measure(run)
                marks.endInterval("Moving", mark)
                say(String(
                    format: "FRAMES %@ %@: %d frames at %.1f fps, worst %.1f ms at %d, %d over budget, %d late, garden drew %.1f",
                    next.rawValue, String(describing: run), r.frames, r.fps, r.worst, r.worstFrame, r.over, r.late, r.drawn))
            }
        }
        say("DONE heat \(info.thermalState.rawValue)")
        finished = true
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func say(_ line: String) {
        print(line)
        fflush(stdout)
    }
}
#endif
#endif
