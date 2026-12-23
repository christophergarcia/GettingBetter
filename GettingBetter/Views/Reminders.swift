import SwiftUI
import UserNotifications

struct Reminders: View {
    private static let checkInHour = 19
    private static let encouragementHour = 10
    @Environment(\.appClock) private var clock
    @AppStorage("daily") private var daily = false
    @AppStorage("kind") private var kind = false
    @AppStorage("milestones") private var milestones = false
    @Environment(Journal.self) private var journal
    @Environment(\.scenePhase) private var phase
    @State private var failed = false
    @MainActor private static var runningTask: Task<Bool, Never>?
    var body: some View {
        Section(L("Local reminders")) {
            Toggle(L("Check in") + " · " + clock.reminderTime(hour: Self.checkInHour), isOn: $daily)
            Toggle(L("Encouragement") + " · " + clock.reminderTime(hour: Self.encouragementHour), isOn: $kind)
            Toggle(L("Milestones"), isOn: $milestones)
            Text(L("Reminders use general wording. Your device may show the app name.")).font(.footnote)
            if failed { Text(L("Check notification permissions in Settings.")) }
        }
        .onChange(of: [daily, kind, milestones]) { _, values in
            let anyEnabled = values.contains(true)
            Task { failed = !(await Self.refresh(journal.data.goals, request: anyEnabled)) }
        }
        .task(id: phase) {
            if phase == .active && (daily || kind || milestones) {
                failed = !(await Self.refresh(journal.data.goals, request: false))
            }
        }
    }

    @MainActor static func refresh(_ goals: [RecoveryGoal], request: Bool = false) async -> Bool {
        let previous = runningTask
        let task = Task<Bool, Never> { @MainActor in
            _ = await previous?.value
            return await performRefresh(goals, request: request)
        }
        runningTask = task
        return await task.value
    }

    @MainActor private static func performRefresh(_ goals: [RecoveryGoal], request: Bool) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let defaults = UserDefaults.standard
        center.removeAllPendingNotificationRequests()
        guard ["daily", "kind", "milestones"].contains(where: defaults.bool(forKey:)) else { return true }
        do {
            if request {
                guard try await center.requestAuthorization(options: [.alert]) else { return false }
            } else {
                let settings = await center.notificationSettings()
                if settings.authorizationStatus == .denied { return false }
            }
            func send(_ id: String, _ body: String, _ when: DateComponents, repeats: Bool) async throws {
                let content = UNMutableNotificationContent()
                content.body = L(body)
                let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: repeats)
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
            if defaults.bool(forKey: "daily") {
                try await send(
                    "daily", "A moment for yourself?", DateComponents(hour: checkInHour, minute: 0), repeats: true)
            }
            if defaults.bool(forKey: "kind") {
                try await send(
                    "kind", "Small steps count, too.", DateComponents(hour: encouragementHour, minute: 0), repeats: true)
            }
            if defaults.bool(forKey: "milestones") {
                let cal = Calendar.current
                let dates = Growth.milestoneDates(for: goals, after: Date(), calendar: cal)
                for (i, date) in dates.enumerated() {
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
