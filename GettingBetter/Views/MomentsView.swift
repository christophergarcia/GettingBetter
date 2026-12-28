import SwiftUI

struct MomentsView: View {
    let goal: RecoveryGoal
    let now: Date
    let stage: Int
    let compact: Bool

    @Environment(Journal.self) private var journal
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var type
    @State private var timeline: RecoveryTimeline?
    @State private var loaded: Input?
    @State private var selection = 0
    @State private var adding = false
    @State private var savedMemory: UUID?

    private struct Input: Equatable {
        let revision: UUID
        let calendar: Calendar
        let day: Date
        let stage: Int
    }

    var body: some View {
        let input = Input(revision: journal.data.revision, calendar: calendar,
                          day: calendar.startOfDay(for: now), stage: stage)
        VStack(spacing: 0) {
            if let timeline {
                content(timeline)
                    .sheet(isPresented: $adding) {
                        AddMemory(goalID: goal.id, start: timeline.start) { savedMemory = $0 }
                    }
            } else if loaded == nil {
                Color.clear.frame(height: 215).accessibilityHidden(true)
            }
        }
        .task(id: input) {
            // The outer clock ticks every minute. Only prepare the sorted dates on a change.
            guard input != loaded else { return }
            let goal = goal, calendar = calendar
            let result = await Task.detached(priority: .userInitiated) {
                RecoveryTimeline(goal: goal, now: Date(), calendar: calendar)
            }.value
            guard !Task.isCancelled else { return }
            loaded = input
            timeline = result
            guard let result else { return }
            let saved = savedMemory.flatMap { id in result.moments.firstIndex { $0.kind == .memory(id) } }
            selection = saved ?? result.initialIndex
            savedMemory = nil
        }
    }

    private func content(_ timeline: RecoveryTimeline) -> some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 0))
        return VStack(alignment: .leading, spacing: 6) {
            layout {
                Text(L("Moments")).font(.headline).accessibilityAddTraits(.isHeader)
                HStack(spacing: 0) {
                    Button { adding = true } label: {
                        Image(systemName: "plus.circle").frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel(L("Add a memory"))
                    .accessibilityIdentifier("addMemory")
                    Spacer(minLength: 0)
                    if timeline.moments.count > 1 {
                        MomentStep(timeline: timeline, selection: $selection, delta: -1)
                        MomentStep(timeline: timeline, selection: $selection, delta: 1)
                    }
                }
            }
            MomentReadout(timeline: timeline, selection: $selection, compact: compact)
        }
    }
}

// Dragging only updates the controls and selected entry, not the journal or the layout of the overview.
private struct MomentStep: View {
    let timeline: RecoveryTimeline
    @Binding var selection: Int
    let delta: Int

    var body: some View {
        let next = selection + delta
        Button { selection = next } label: {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.body.weight(.semibold)).frame(minWidth: 44, minHeight: 44)
                .background(Color.fern.opacity(0.08), in: Circle().inset(by: 5))
        }
        .disabled(!timeline.moments.indices.contains(next))
        .accessibilityLabel(L(delta < 0 ? "Previous moment" : "Next moment"))
        .accessibilityIdentifier(delta < 0 ? "previousMoment" : "nextMoment")
    }
}

private struct MomentReadout: View {
    @Environment(Journal.self) private var journal
    let timeline: RecoveryTimeline
    @Binding var selection: Int
    let compact: Bool
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .callout) private var detailHeight = 40

    var body: some View {
        let moment = timeline.moments[selection]
        let date = moment.date.formatted(date: .abbreviated, time: .omitted)
        let category = moment.category, description = moment.description
        let multiDay = timeline.start != timeline.end
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 4) {
                MomentPlot(timeline: timeline, selection: $selection)
                    .frame(height: multiDay ? (compact ? 66 : 94) : 48)
                if multiDay {
                    HStack {
                        Text(timeline.start.formatted(date: .abbreviated, time: .omitted))
                        Spacer(minLength: 4)
                        if !type.isAccessibilitySize, timeline.stops.count > 1 {
                            Text(L("Drag to explore"))
                            Spacer(minLength: 4)
                        }
                        Text(L("Today"))
                    }.font(.caption.weight(.medium)).foregroundStyle(.primary)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Journey timeline"))
            .accessibilityValue([date, category, description].joined(separator: ", "))
            .accessibilityHint(L("Move between dates to explore your memories, milestones and world events."))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: move(1, in: timeline)
                case .decrement: move(-1, in: timeline)
                @unknown default: break
                }
            }
            .accessibilityIdentifier("momentPlot")
            VStack(alignment: .leading, spacing: 5) {
                Label(category + " · " + date, systemImage: moment.icon)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.fern)
                Text(description).font(.callout).fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: detailHeight, alignment: .topLeading)
            }
            .padding(.top, 8)
            .accessibilityHidden(true)
            if case .memory(let id) = moment.kind,
                let voice = journal.active?.memories?.first(where: { $0.id == id })?.voiceNote {
                MemoryPlayback(data: voice).id(id)
            }
        }
    }

    private func move(_ delta: Int, in timeline: RecoveryTimeline) {
        let next = selection + delta
        if timeline.moments.indices.contains(next) { selection = next }
    }

}

private extension RecoveryTimeline.Moment {
    var category: String {
        switch kind {
        case .memory: L("Memory")
        case .milestone: L("Milestone")
        case .world: L("In the world")
        }
    }

    var icon: String {
        switch kind {
        case .memory: "heart.fill"
        case .milestone: "flag.fill"
        case .world: "globe.americas.fill"
        }
    }

    var description: String {
        if case .memory = kind { return text }
        return L(text)
    }
}

private extension RecoveryTimeline {
    static let inset: CGFloat = 12

    func point(for moment: Moment, in size: CGSize) -> CGPoint {
        let rise = stops.count > 1 ? CGFloat(moment.dayIndex) / CGFloat(stops.count - 1) : 0.5
        return CGPoint(x: Self.inset + max(1, size.width - 2 * Self.inset) * moment.position,
                       y: size.height - Self.inset - rise * (size.height - 2 * Self.inset))
    }
}

// Keep the shaded line cached as the selection moves. Each new snapshot is immutable.
private struct MomentLine: View, Equatable {
    let timeline: RecoveryTimeline

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.timeline === rhs.timeline }

    var body: some View {
        Canvas { context, size in
            let inset = RecoveryTimeline.inset
            let width = max(1, size.width - 2 * inset)
            let last = timeline.stops.count - 1
            // Bound drawing work by graph width even for decades of daily notes.
            let step = max(1, Int(ceil(CGFloat(last) / width)))
            var points = stride(from: 0, to: last, by: step).map {
                timeline.point(for: timeline.moments[timeline.stops[$0]], in: size)
            }
            let end = timeline.point(for: timeline.moments[timeline.stops[last]], in: size)
            points.append(end)
            var line = Path()
            line.move(to: CGPoint(x: inset, y: points[0].y))
            for (a, b) in zip(points, points.dropFirst()) {
                let dx = (b.x - a.x) * 0.38
                line.addCurve(to: b, control1: CGPoint(x: a.x + dx, y: a.y), control2: CGPoint(x: b.x - dx, y: b.y))
            }
            line.addLine(to: CGPoint(x: size.width - inset, y: end.y))
            var fill = line
            fill.addLine(to: CGPoint(x: size.width - inset, y: size.height))
            fill.addLine(to: CGPoint(x: inset, y: size.height))
            fill.closeSubpath()
            context.fill(fill, with: .linearGradient(
                Gradient(colors: [Color.fern.opacity(0.26), Color.fern.opacity(0.015)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            context.stroke(line, with: .color(.fern), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            var previous: CGPoint?
            for (index, p) in points.enumerated() {
                if let previous, hypot(p.x - previous.x, p.y - previous.y) < 10 { continue }
                previous = p
                let moment = timeline.moments[timeline.stops[min(last, index * step)]]
                if case .memory = moment.kind, points.count < Int(width / 10) {
                    let heart = Text(Image(systemName: "heart.fill")).font(.system(size: 10)).foregroundStyle(Color.fern)
                    let halo = CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)
                    context.fill(Path(ellipseIn: halo), with: .color(.cardSurface))
                    context.draw(heart, at: p)
                    continue
                }
                let dot = Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
                context.fill(dot, with: .color(.cardSurface))
                context.stroke(dot, with: .color(.fern), lineWidth: 2)
            }
        }
    }
}

private struct MomentPlot: View {
    let timeline: RecoveryTimeline
    @Binding var selection: Int

    var body: some View {
        GeometryReader { proxy in
            let p = timeline.point(for: timeline.moments[selection], in: proxy.size)
            MomentLine(timeline: timeline).equatable()
                .overlay {
                    Path { path in
                        path.move(to: CGPoint(x: p.x, y: 0))
                        path.addLine(to: CGPoint(x: p.x, y: proxy.size.height))
                    }.stroke(Color.fern.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    Circle().fill(Color.fern)
                        .overlay(Circle().strokeBorder(Color.cardSurface, lineWidth: 2.5))
                        .frame(width: 17, height: 17)
                        .background(Circle().fill(Color.fern.opacity(0.18)).padding(-3.5))
                        .position(p)
                }
                .contentShape(Rectangle())
                .onTapGesture { select($0.x, width: proxy.size.width) }
                .gesture(HorizontalScrub { select($0, width: proxy.size.width) })
        }
        #if targetEnvironment(simulator)
        .onAppear {
            if FrameBudget.shared.journal != nil {
                FrameBudget.shared.scrubMoment = { x in selection = timeline.nearest(to: x) }
            }
        }
        .onDisappear { FrameBudget.shared.scrubMoment = nil }
        #endif
    }

    private func select(_ x: CGFloat, width: CGFloat) {
        let inset = RecoveryTimeline.inset
        let index = timeline.nearest(to: (x - inset) / max(1, width - 2 * inset))
        if index != selection { selection = index }
    }
}

// Reject vertical gestures before recognizing a pan so the enclosing ScrollView
// can start a fast swipe anywhere on the plot, including on iOS 26.
private struct HorizontalScrub: UIGestureRecognizerRepresentable {
    let select: (CGFloat) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        if pan.state == .began || pan.state == .changed || pan.state == .ended {
            select(context.converter.localLocation.x)
        }
    }
}

private struct AddMemory: View {
    let goalID: UUID
    let start: Date
    let saved: (UUID) -> Void
    @Environment(Journal.self) private var journal
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var date = Date()
    @State private var revisitOnThisDay = false
    @State private var voice = VoiceNoteController()

    var body: some View {
        NavigationStack {
            Form {
                TextField(L("An action, victory or memory"), text: $text, axis: .vertical)
                    .accessibilityIdentifier("memoryText")
                MemoryRecording(audio: voice, text: $text)
                DatePicker(L("Date"), selection: $date, in: start...max(start, Date()), displayedComponents: .date)
                Toggle(L("Include in On this day"), isOn: $revisitOnThisDay)
            }
            .paperList()
            .onDisappear { voice.cleanup() }
            .navigationTitle(L("Add a memory"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save")) {
                        if let memory = journal.remember(
                            text, on: date, for: goalID, revisitOnThisDay: revisitOnThisDay, voiceNote: voice.clip)
                        {
                            saved(memory.id)
                        }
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
