import Foundation

/// One stop per local day, with all of that day's entries available in sequence.
/// The graph rises once per marked date. It doesn't assign a rating to recovery.
final class RecoveryTimeline: Sendable {
    enum Kind: Equatable, Sendable {
        case memory(UUID), milestone, world
    }

    struct Moment: Sendable {
        let date: Date
        let position: Double
        let kind: Kind
        let text: String
        let dayIndex: Int
    }

    let start: Date
    let end: Date
    let moments: [Moment]
    let stops: [Int]
    let initialIndex: Int

    init?(goal: RecoveryGoal, now: Date, calendar: Calendar = .current, world: [WorldMoment] = WorldMoment.all) {
        // Like the milestone collection, keep earlier progress visible across restarts.
        let anchor = goal.gardenStart(calendar: calendar)
        guard goal.tracking != .gentle, anchor <= now else { return nil }
        let first = calendar.startOfDay(for: anchor)
        let today = calendar.startOfDay(for: now)
        start = first
        end = today
        let span = calendar.dateComponents([.day], from: first, to: today).day ?? 0
        var entries: [(date: Date, kind: Kind, text: String)] = []

        // Stable sorting puts a personal memory first on shared dates. The journal
        // stores new memories at the front, including ones added retrospectively.
        for memory in goal.memories ?? [] where memory.date >= first && memory.date <= now {
            entries.append((calendar.startOfDay(for: memory.date), .memory(memory.id), memory.text))
        }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        for event in world {
            let parts = DateComponents(year: event.year, month: event.month, day: event.day)
            guard let date = gregorian.date(from: parts), date >= first, date <= now else { continue }
            entries.append((calendar.startOfDay(for: date), .world, event.title))
        }
        entries.append((first, .milestone, HomeSpace.milestones[0]))
        for (index, step) in Growth.steps.enumerated() {
            guard let date = calendar.date(byAdding: step.0, value: step.1, to: anchor), date <= now else { break }
            entries.append((calendar.startOfDay(for: date), .milestone, HomeSpace.milestones[index + 1]))
        }

        entries.sort { $0.date < $1.date }
        var marks: [Int] = []
        var result: [Moment] = []
        var position = 0.5
        var memoryIndex: Int?
        var worldIndex: Int?
        for entry in entries {
            if result.last?.date != entry.date {
                marks.append(result.count)
                if span > 0 {
                    let days = calendar.dateComponents([.day], from: first, to: entry.date).day ?? 0
                    position = Double(days) / Double(span)
                }
                if case .memory = entry.kind { memoryIndex = result.count }
                if case .world = entry.kind { worldIndex = result.count }
            }
            result.append(Moment(date: entry.date, position: position, kind: entry.kind, text: entry.text,
                                 dayIndex: marks.count - 1))
        }
        moments = result
        stops = marks
        initialIndex = memoryIndex ?? worldIndex ?? (result.count - 1)
    }

    /// Binary search keeps the cost of following a finger independent of the number of empty days.
    func nearest(to position: Double) -> Int {
        var low = 0, high = stops.count - 1
        while low < high {
            let mid = (low + high) / 2
            let boundary = (moments[stops[mid]].position + moments[stops[mid + 1]].position) / 2
            if position <= boundary { high = mid } else { low = mid + 1 }
        }
        return stops[low]
    }
}
