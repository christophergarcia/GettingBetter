import Foundation

struct Insights {
    let entries: [DailyCheckIn]
    var comparison: (recent: Double, previous: Double)? {
        let rated = entries.sorted { $0.date > $1.date }.compactMap(\.mood).map { Double($0.rawValue) }
        guard rated.count >= 10 else { return nil }
        return (rated.prefix(5).reduce(0, +) / 5, rated.dropFirst(5).prefix(5).reduce(0, +) / 5)
    }
    var association: HALTFlag? {
        let rated = entries.filter { $0.urgeLevel != nil }
        guard rated.count >= 10, Set(rated.map { Calendar.current.startOfDay(for: $0.date) }).count >= 5 else {
            return nil
        }
        for flag in HALTFlag.allCases {
            let yes = rated.filter { $0.haltFlags.contains(flag) }.compactMap(\.urgeLevel)
            let no = rated.filter { !$0.haltFlags.contains(flag) }.compactMap(\.urgeLevel)
            guard yes.count >= 5, no.count >= 5 else { continue }
            if Double(yes.reduce(0, +)) / Double(yes.count) >= Double(no.reduce(0, +)) / Double(no.count) + 1 {
                return flag
            }
        }
        return nil
    }
}
