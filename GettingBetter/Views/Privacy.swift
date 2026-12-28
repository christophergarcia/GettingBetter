import WidgetKit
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

private struct AppLockedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var appLocked: Bool {
        get { self[AppLockedKey.self] }
        set { self[AppLockedKey.self] = newValue }
    }
}

private struct LockAccessibility: ViewModifier {
    let hidden: Bool
    func body(content: Content) -> some View {
        if hidden {
            content.accessibilityHidden(true)
        } else {
            content
        }
    }
}

struct Privacy: View {
    @Environment(Journal.self) private var journal
    #if !LOCAL_ONLY
    @Environment(CloudMirror.self) private var cloud
    #endif
    @AppStorage("protect") private var protect = false
    @State private var export: ExportFile?
    @State private var exporting = false
    @State private var preparingExport = false
    @State private var deleting = false
    @State private var message = ""
    @State private var resolve = false
    @State private var confirmCloud = false
    @State private var confirmRelink = false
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
            #if !LOCAL_ONLY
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
            }.disabled(syncing || journal.preview)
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
            } else if cloud.needsRelink {
                Button(L("Start fresh sync")) { confirmRelink = true }
                    .disabled(syncing || journal.preview)
                    .confirmationDialog(
                        L("Link this device’s local journal with the signed-in iCloud account? Local records stay on this device."),
                        isPresented: $confirmRelink, titleVisibility: .visible
                    ) {
                        Button(L("Start fresh sync")) {
                            cloud.resetLink()
                            cloud.enabled = true
                            Task { await cloud.sync(journal) }
                        }
                    }
            }
            if cloud.busy { ProgressView() }
            if !cloud.message.isEmpty { Text(L(cloud.message)) }
            #endif
            Text(
                L(
                    "Export includes all private entries and photos in plain JSON. Choose a secure location. Shared cards and exported files stay outside the app."
                ))
            Button {
                guard !preparingExport else { return }
                preparingExport = true
                let snapshot = journal.data
                Task {
                    defer { preparingExport = false }
                    do {
                        let data = try await Task.detached(priority: .userInitiated) {
                            try Vault.encode(snapshot)
                        }.value
                        export = ExportFile(data)
                        exporting = true
                    } catch { message = "Couldn’t save the file. Try again." }
                }
            } label: {
                if preparingExport {
                    ProgressView()
                } else {
                    Text(L("Export journal"))
                }
            }
            .disabled(preparingExport)
            .fileExporter(
                isPresented: $exporting, document: export, contentType: .json, defaultFilename: "Journal"
            ) {
                if case .failure = $0 { message = "Couldn’t save the file. Try again." }
                export = nil
            }
            Button(L("Delete data"), role: .destructive) { deleting = true }
                .disabled(syncing || journal.preview)
                .confirmationDialog(
                    L("Erase all history, photos, plans and settings? This cannot be undone."),
                    isPresented: $deleting, titleVisibility: .visible
                ) {
                    Button(L("Erase only this device"), role: .destructive) { erase(includeCloud: false) }
                    #if !LOCAL_ONLY
                    Button(L("Erase device and private iCloud"), role: .destructive) { erase(includeCloud: true) }
                    #endif
                }
            if !message.isEmpty { Text(L(message)) }
        }
    }

    private var syncing: Bool {
        #if LOCAL_ONLY
        false
        #else
        cloud.busy
        #endif
    }
    private func erase(includeCloud: Bool) {
        Task {
            guard !syncing else { return }
            do {
                #if !LOCAL_ONLY
                if includeCloud { try await cloud.removeCloud() }
                cloud.clear()
                #endif
                try journal.adopt(Archive())
                journal.space = .garden
                journal.scenery = Scenery()
                journal.vault.defaults.removeObject(forKey: "scenery")
                journal.welcomeBack = false
                journal.vault.defaults.removeObject(forKey: "lastVisit")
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
    #if !LOCAL_ONLY
    @State private var cloud = CloudMirror()
    #endif
    @State private var cover: UIWindow?
    @State private var authenticating = false
    private var locked: Bool { protect && !unlocked }

    private var widgetClock: RecoveryClock? {
        guard !protect, journal.data.welcomed, !journal.data.discreet else { return nil }
        return journal.active?.recoveryClock()
    }

    private func updateWidget(_ clock: RecoveryClock?) {
        guard !journal.preview, journal.vault.file == Vault.local.file, let file = RecoveryClock.file else { return }
        if let clock {
            guard RecoveryClock.load() != clock else { return }
            do {
                var url = file
                try JSONEncoder().encode(clock).write(to: url, options: [.atomic, .completeFileProtection])
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                try url.setResourceValues(values)
            } catch {
                try? FileManager.default.removeItem(at: file)
            }
        } else {
            guard FileManager.default.fileExists(atPath: file.path) else { return }
            try? FileManager.default.removeItem(at: file)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: RecoveryClock.kind)
    }

    var body: some View {
        ZStack {
            #if LOCAL_ONLY
            ContentView()
                .environment(\.appLocked, locked)
                .opacity(locked ? 0 : 1)
                .allowsHitTesting(!locked)
                .modifier(LockAccessibility(hidden: locked))
            #else
            ContentView()
                .environment(cloud)
                .environment(\.appLocked, locked)
                .opacity(locked ? 0 : 1)
                .allowsHitTesting(!locked)
                .modifier(LockAccessibility(hidden: locked))
                .task(id: phase) {
                    if phase == .active && !locked && cloud.enabled { await cloud.sync(journal) }
                }
                .task(id: journal.data.revision) {
                    guard cloud.enabled, journal.data.revision != journal.lastAdoptedRevision else { return }
                    do { try await Task.sleep(for: .seconds(2)) } catch { return }
                    await cloud.sync(journal)
                }
            #endif
            if locked {
                Color.paper.ignoresSafeArea()
                    .overlay {
                        Button {
                            Task {
                                authenticating = true
                                unlocked = await authenticate()
                                authenticating = false
                            }
                        } label: {
                            Label(L("Unlock journal"), systemImage: "lock.fill")
                        }
                        .gardenProminentButton().disabled(authenticating)
                    }
            }
        }
        .onChange(of: widgetClock, initial: true) { _, clock in updateWidget(clock) }
        .onChange(of: protect) { _, enabled in unlocked = enabled }
        .onChange(of: locked) { _, isLocked in
            if isLocked { SoundManager.shared.silencePad() }
        }
        .onChange(of: phase) { _, state in
            if state == .active {
                cover?.isHidden = true
                cover = nil
            } else {
                journal.flush()
                if state == .background {
                    unlocked = false
                    SoundManager.shared.silencePad()
                }
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                guard cover == nil,
                    let scene = scenes.first(where: {
                        $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive
                    }) ?? scenes.first
                else {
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
