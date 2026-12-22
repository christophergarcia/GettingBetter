import SwiftUI

@main
struct GettingBetterApp: App {
    @State private var journal = Journal()
    #if targetEnvironment(simulator)
    init() { FrameBudget.shared.listen(to: journal) }
    #endif
    #if GARDEN_DEVICE_TEST
    // A stray touch during a test must never call or text anyone.
    private var root: some View {
        SmoothnessRun().environment(\.openURL, OpenURLAction { _ in .discarded })
    }
    #else
    private var root: some View { ProtectedRoot() }
    #endif
    var body: some Scene {
        WindowGroup {
            if journal.readable {
                root
                    .environment(journal)
                    .fontDesign(.rounded)
                    .safeAreaInset(edge: .top) {
                        if journal.failure {
                            Button(L("Changes not saved. Retry")) { journal.save() }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(.regularMaterial)
                        }
                    }
                    .modifier(HolidayTheme())
            } else {
                ContentUnavailableView {
                    Label(L("Your journal couldn’t open"), systemImage: "lock")
                } description: {
                    Text(
                        L(
                            journal.unreadableReason == .damaged
                                ? "Your records haven’t been replaced. This file may be damaged or from a newer version of the app."
                                : "Your records haven’t been replaced. Unlock your device and reopen the app."))
                } actions: {
                    Button(L("Try again")) { journal.retryOpen() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}
