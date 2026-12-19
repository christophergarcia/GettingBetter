import LocalAuthentication
import SwiftUI
import UserNotifications

@MainActor func authenticate() async -> Bool {
    let context = LAContext()
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return false }
    return
        (try? await context.evaluatePolicy(
            .deviceOwnerAuthentication, localizedReason: L("Unlock your private journal."))) == true
}

struct Privacy: View {
    @Environment(Journal.self) private var journal
    @Environment(CloudMirror.self) private var cloud
    @AppStorage("protect") private var protect = false
    @State private var export: ExportFile?
    @State private var exporting = false
    @State private var deleting = false
    @State private var message = ""
    @State private var resolve = false
    @State private var confirmCloud = false
    var body: some View {
        Section(L("Privacy")) {
            Text(
                L(
                    "Your protected journal stays on this device by default. No ads, analytics or developer accounts. Switcher previews are covered."
                ))
            Button(L(protect ? "Turn off app lock" : "Require device authentication")) {
                Task {
                    if await authenticate() {
                        protect.toggle()
                        message = ""
                    } else {
                        message = "Authentication unavailable or canceled."
                    }
                }
            }
            Text(
                L(
                    "Optional sync copies your whole journal, including photos and contacts, to your private iCloud database. Turning sync off leaves that copy there."
                ))
            Button(L(cloud.enabled ? "Turn off iCloud sync" : "Enable private iCloud sync")) {
                if cloud.enabled {
                    cloud.enabled = false
                    cloud.message = ""
                } else {
                    confirmCloud = true
                }
            }.confirmationDialog(L("Copy your journal to private iCloud?"), isPresented: $confirmCloud) {
                Button(L("Enable private iCloud sync")) {
                    cloud.enabled = true
                    Task { await cloud.sync(journal) }
                }
            }.disabled(cloud.busy || journal.preview)
            if cloud.enabled {
                Button(L("Sync now")) { Task { await cloud.sync(journal) } }.disabled(cloud.busy)
                if cloud.conflict != nil {
                    Button(L("Choose a copy")) { resolve = true }
                        .confirmationDialog(L("Replace the other copy permanently?"), isPresented: $resolve) {
                            Button(L("Keep local"), role: .destructive) {
                                Task { await cloud.sync(journal, prefer: .local) }
                            }
                            Button(L("Keep iCloud"), role: .destructive) {
                                Task { await cloud.sync(journal, prefer: .remote) }
                            }
                        }
                }
            }
            if cloud.busy { ProgressView() }
            if !cloud.message.isEmpty { Text(L(cloud.message)) }
            Text(
                L(
                    "Export includes all private entries and photos in plain JSON. Choose a secure location. Shared cards and exported files stay outside the app."
                ))
            Button(L("Export journal")) {
                do {
                    export = try ExportFile(JSONEncoder().encode(journal.data))
                    exporting = true
                } catch { message = "Couldn’t save the file. Try again." }
            }.fileExporter(
                isPresented: $exporting, document: export, contentType: .json, defaultFilename: "Journal"
            ) {
                if case .failure = $0 { message = "Couldn’t save the file. Try again." }
                export = nil
            }
            Button(L("Delete data"), role: .destructive) { deleting = true }
                .disabled(cloud.busy || journal.preview)
                .confirmationDialog(
                    L("Erase all history, photos, plans and settings? This cannot be undone."),
                    isPresented: $deleting, titleVisibility: .visible
                ) {
                    Button(L("Erase only this device"), role: .destructive) { erase(includeCloud: false) }
                    Button(L("Erase device and private iCloud"), role: .destructive) { erase(includeCloud: true) }
                }
            if !message.isEmpty { Text(L(message)) }
        }
    }

    private func erase(includeCloud: Bool) {
        Task {
            guard !cloud.busy else { return }
            do {
                if includeCloud { try await cloud.removeCloud() }
                cloud.clear()
                try journal.adopt(Archive())
                for name in ["daily", "kind", "milestones", "protect"] {
                    UserDefaults.standard.removeObject(forKey: name)
                }
                let center = UNUserNotificationCenter.current()
                center.removeAllPendingNotificationRequests()
                center.removeAllDeliveredNotifications()
                export = nil
                message = "Data erased"
            } catch { message = "Couldn’t finish deletion. Check your connection and try again." }
        }
    }
}

struct ProtectedRoot: View {
    @Environment(\.scenePhase) private var phase
    @Environment(Journal.self) private var journal
    @AppStorage("protect") private var protect = false
    @State private var unlocked = false
    @State private var cloud = CloudMirror()
    @State private var cover: UIWindow?
    @State private var authenticating = false
    var body: some View {
        Group {
            if protect && !unlocked {
                Button {
                    Task {
                        authenticating = true
                        unlocked = await authenticate()
                        authenticating = false
                    }
                } label: {
                    Label(L("Unlock journal"), systemImage: "lock.fill")
                }
                .buttonStyle(.borderedProminent).disabled(authenticating)
            } else {
                ContentView().environment(cloud)
                    .task(id: phase) {
                        if phase == .active && cloud.enabled { await cloud.sync(journal) }
                    }
                    .task(id: journal.data.revision) {
                        guard cloud.enabled else { return }
                        do { try await Task.sleep(for: .seconds(2)) } catch { return }
                        await cloud.sync(journal)
                    }
            }
        }
        .onChange(of: protect) { _, enabled in unlocked = enabled }
        .onChange(of: phase) { _, state in
            if state == .active {
                cover?.isHidden = true
                cover = nil
            } else {
                if state == .background {
                    unlocked = false
                    SoundManager.shared.silencePad()
                }
                guard cover == nil, let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
                    return
                }
                let shield = UIWindow(windowScene: scene)
                shield.windowLevel = .alert + 1
                shield.rootViewController = UIHostingController(
                    rootView: Color.paper.ignoresSafeArea()
                        .overlay { Image(systemName: "leaf.fill").font(.largeTitle).foregroundStyle(Color.fern) })
                shield.isHidden = false
                cover = shield
            }
        }
    }
}
