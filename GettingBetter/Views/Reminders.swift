import SwiftUI
import UserNotifications

struct Reminders: View {
    @AppStorage("daily") private var daily = false
    @AppStorage("kind") private var kind = false
    @AppStorage("milestones") private var milestones = false
    @Environment(Journal.self) private var journal
    @State private var failed = false
    var body: some View {
        Section(L("Local reminders")) {
            Toggle(L("Check in") + " · 19:00", isOn: $daily)
            Toggle(L("Encouragement") + " · 10:00", isOn: $kind)
            Toggle(L("Milestones"), isOn: $milestones)
            Text(L("Reminders use general wording. Your device may show the app name.")).font(.footnote)
            if failed { Text(L("Check notification permissions in Settings.")) }
        }.onChange(of: [daily, kind, milestones]) {
            Task { failed = !(await Self.refresh(journal.data.goals, request: true)) }
        }
    }

    static func refresh(_ goals: [RecoveryGoal], request: Bool = false) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let defaults = UserDefaults.standard
        center.removeAllPendingNotificationRequests()
        guard ["daily", "kind", "milestones"].contains(where: defaults.bool(forKey:)) else { return true }
        do {
            if request {
                guard try await center.requestAuthorization(options: [.alert]) else { return false }
            }
            func send(_ id: String, _ body: String, _ when: DateComponents, repeats: Bool) async throws {
                let content = UNMutableNotificationContent()
                content.body = L(body)
                let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: repeats)
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
            if defaults.bool(forKey: "daily") {
                try await send(
                    "daily", "A moment for yourself?", DateComponents(hour: 19, minute: 0), repeats: true)
            }
            if defaults.bool(forKey: "kind") {
                try await send(
                    "kind", "Small steps count, too.", DateComponents(hour: 10, minute: 0), repeats: true)
            }
            if defaults.bool(forKey: "milestones") {
                let cal = Calendar.current
                let dates = goals.flatMap { goal in
                    Growth.steps.compactMap { cal.date(byAdding: $0.0, value: $0.1, to: goal.gardenStart()) }
                }.filter { $0 > Date() }
                for (i, date) in Set(dates).sorted().prefix(60).enumerated() {
                    try await send(
                        "m\(i)", "Something new is waiting.",
                        cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date),
                        repeats: false)
                }
            }
            return true
        } catch { return false }
    }
}
